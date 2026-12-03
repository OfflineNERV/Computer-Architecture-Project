`default_nettype none

// A set associative cache. `hart` instantiates two of them, one as the
// instruction cache and one as the data cache, and passes the same five
// parameters to both. The replacement, write, and prefetch rules are in
// `documentation/phase_5.pdf`.
//
// Overview of this implementation
// -------------------------------
//  * Lookups are combinational: on a hit, o_ready is high and o_rdata is
//    valid in the same cycle (just like phase 4's memory).
//  * Load miss: a one-cycle block read is sent, o_ready stays low until the
//    block arrives. The arriving block is forwarded straight to the CPU in
//    the same cycle it is written into the cache.
//  * Store hit: write-back (line updated, marked dirty).
//    Store miss: write-through, no allocate (only the stored bytes are sent
//    to memory), no stall.
//  * Replacement: lowest numbered invalid way first, otherwise LRU
//    (EVICT_POLICY = 0) or tree PLRU (EVICT_POLICY = 1).
//  * Next-line prefetch (PREFETCH_EN = 1): on a load miss, the next block is
//    requested the cycle after the demand request (skipped if it is already
//    cached). The CPU resumes when the demand block arrives. When the
//    prefetched block arrives, the CPU is stalled for that one cycle
//    (option B) while the line is stored.
//  * Flush (i_flush): writes every dirty line back to memory, one per cycle,
//    and holds o_ready low until done. The hart raises it for the final
//    ebreak so main memory is up to date when the program halts.
module cache #(
    // Replacement policy: 0 = LRU, 1 = PLRU.
    parameter EVICT_POLICY = 0,
    // Lines per set: 1 = direct mapped, the number of lines = fully
    // associative.
    parameter NUM_WAYS     = 1,
    // Data capacity in KB. Tags, valid bits and dirty bits are not counted.
    parameter CACHE_SIZE   = 16,
    // Bytes per line.
    parameter BLOCK_SIZE   = 128,
    // Next-line prefetch on a load miss: 1 = on, 0 = off.
    parameter PREFETCH_EN  = 0
) (
    // Global clock.
    input  wire                    i_clk,
    // Synchronous active-high reset.
    input  wire                    i_rst,
    // CPU side: the phase 4 data memory port, plus `o_ready` to stall the
    // pipeline while the cache waits on main memory.
    input  wire                    i_ren,
    input  wire                    i_wen,
    input  wire [31:0]             i_addr,
    input  wire [ 3:0]             i_mask,
    input  wire [31:0]             i_wdata,
    // Write all dirty lines back to memory (used at halt).
    input  wire                    i_flush,
    output wire                    o_ready,
    output wire [31:0]             o_rdata,
    // Memory side: one whole line (BLOCK_SIZE bytes) per transfer.
    output wire                    o_mem_rd,
    output wire [31:0]             o_mem_rd_addr,
    input  wire                    i_mem_valid,
    input  wire [BLOCK_SIZE*8-1:0] i_mem_rd_data,
    output wire                    o_mem_wr,
    output wire [31:0]             o_mem_wr_addr,
    output wire [BLOCK_SIZE*8-1:0] o_mem_wr_data,
    output wire [BLOCK_SIZE-1:0]   o_mem_wr_be,
    //sram
    input  wire [CACHE_SIZE*1024*8-1:0]                                                                        i_sram_data,
    output wire                                                                                                o_sram_data_we,
    output wire [$clog2((CACHE_SIZE*1024)/BLOCK_SIZE)-1:0]                                                     o_sram_data_waddr,
    output wire [BLOCK_SIZE*8-1:0]                                                                             o_sram_data_wdata,
    input  wire [((CACHE_SIZE*1024)/BLOCK_SIZE)*(32-$clog2(BLOCK_SIZE)-$clog2(((CACHE_SIZE*1024)/BLOCK_SIZE)/NUM_WAYS))-1:0] i_sram_tag,
    output wire                                                                                                o_sram_tag_we,
    output wire [$clog2((CACHE_SIZE*1024)/BLOCK_SIZE)-1:0]                                                     o_sram_tag_waddr,
    output wire [32-$clog2(BLOCK_SIZE)-$clog2(((CACHE_SIZE*1024)/BLOCK_SIZE)/NUM_WAYS)-1:0]                    o_sram_tag_wdata
);
    // ------------------------------------------------------------------
    // Geometry
    // ------------------------------------------------------------------
    localparam LINE_W    = BLOCK_SIZE * 8;
    localparam NUM_LINES = (CACHE_SIZE * 1024) / BLOCK_SIZE;
    localparam NUM_SETS  = NUM_LINES / NUM_WAYS;
    localparam OFF_BITS  = $clog2(BLOCK_SIZE);
    localparam IDX_BITS  = $clog2(NUM_SETS);
    localparam IDX_W     = (IDX_BITS == 0) ? 1 : IDX_BITS;
    localparam BLK_BITS  = 32 - OFF_BITS;          // block address width
    localparam TAG_BITS  = BLK_BITS - IDX_BITS;
    localparam WORD_BITS = OFF_BITS - 2;           // word index within line
    localparam WW        = (WORD_BITS == 0) ? 1 : WORD_BITS;
    localparam WORDS     = BLOCK_SIZE / 4;
    // Width of a way index. Written without $clog2 because the course
    // validator rejects the function call in this conditional localparam.
    // Legal cache configurations use power-of-two NUM_WAYS values.
    localparam WAY_W     = (NUM_WAYS <= 2)  ? 1 :
                           (NUM_WAYS <= 4)  ? 2 :
                           (NUM_WAYS <= 8)  ? 3 :
                           (NUM_WAYS <= 16) ? 4 :
                           (NUM_WAYS <= 32) ? 5 : 6;
    localparam LZ        = OFF_BITS + 3;           // log2(LINE_W)
    localparam LINE_IDX_W = $clog2(NUM_LINES);

    localparam [IDX_W-1:0] LAST_SET = NUM_SETS - 1;
    localparam [WAY_W-1:0] LAST_WAY = NUM_WAYS - 1;

    // ------------------------------------------------------------------
    // Controller state
    // ------------------------------------------------------------------
    reg                 dem_out;    // demand read in flight
    reg  [BLK_BITS-1:0] dem_blk;
    reg                 pf_issue;   // prefetch read to send this cycle
    reg                 pf_out;     // prefetch read in flight
    reg  [BLK_BITS-1:0] pf_blk;
    reg                 flush_done;
    reg  [IDX_W-1:0]    fl_set;
    reg  [WAY_W-1:0]    fl_way;

    // ------------------------------------------------------------------
    // Address decode
    // ------------------------------------------------------------------
    wire [BLK_BITS-1:0] cpu_blk  = i_addr[31:OFF_BITS];
    wire [BLK_BITS-1:0] nl_blk   = cpu_blk + 1'b1;   // index overflow carries into tag
    wire [BLK_BITS-1:0] fill_blk = dem_out ? dem_blk : pf_blk;

    wire [IDX_W-1:0]    cpu_idx, nl_idx, fill_idx, upd_idx;
    wire [TAG_BITS-1:0] cpu_tag, nl_tag, fill_tag, vic_tag;
    wire [WW-1:0]       cpu_word;
    wire [31:0]         vic_addr;

    generate
        if (IDX_BITS == 0) begin : g_noidx
            assign cpu_idx  = 1'b0;
            assign nl_idx   = 1'b0;
            assign fill_idx = 1'b0;
            assign cpu_tag  = cpu_blk;
            assign nl_tag   = nl_blk;
            assign fill_tag = fill_blk;
            assign vic_addr = {vic_tag, {OFF_BITS{1'b0}}};
        end else begin : g_idx
            assign cpu_idx  = cpu_blk[IDX_BITS-1:0];
            assign nl_idx   = nl_blk[IDX_BITS-1:0];
            assign fill_idx = fill_blk[IDX_BITS-1:0];
            assign cpu_tag  = cpu_blk[BLK_BITS-1:IDX_BITS];
            assign nl_tag   = nl_blk[BLK_BITS-1:IDX_BITS];
            assign fill_tag = fill_blk[BLK_BITS-1:IDX_BITS];
            assign vic_addr = {vic_tag, upd_idx, {OFF_BITS{1'b0}}};
        end

        if (WORD_BITS == 0) begin : g_noword
            assign cpu_word = 1'b0;
        end else begin : g_word
            assign cpu_word = i_addr[OFF_BITS-1:2];
        end
    endgenerate

    // ------------------------------------------------------------------
    // Control decisions
    // ------------------------------------------------------------------
    wire access   = i_ren | i_wen;
    wire busy     = dem_out | pf_issue | pf_out;
    wire fill_now = i_mem_valid;              // a block arrives (always stored)
    wire fill_dem = fill_now & dem_out;       // ...and it is the demand block
    wire flushing = i_flush & ~flush_done & ~busy & ~fill_now;

    wire [NUM_WAYS-1:0] cpu_match;
    wire [NUM_WAYS-1:0] nl_match;
    wire [NUM_WAYS-1:0] upd_valid;
    wire [NUM_WAYS-1:0] upd_dirty;
    wire [WAY_W-1:0]    hit_way;
    wire [WAY_W-1:0]    repl_way;             // fill victim
    wire [WAY_W-1:0]    upd_way;              // way whose recency is updated
    wire [WAY_W-1:0]    vway;                 // way being filled / flushed

    wire cpu_hit = |cpu_match;

    // CPU accesses are only performed when there is no fill or flush.
    wire quiet      = ~fill_now & ~i_flush;
    wire st_we      = quiet & i_wen & cpu_hit;           // store hit: write-back
    wire ld_hit     = quiet & i_ren & cpu_hit;
    wire ld_miss    = quiet & i_ren & ~cpu_hit & ~busy;  // send demand read
    wire st_through = quiet & i_wen & ~cpu_hit & ~busy;  // store miss: write-through
    wire pf_want    = (PREFETCH_EN != 0) & ld_miss & ~(|nl_match);

    // The demand block is forwarded only if the CPU still wants that line.
    wire fwd_ok = fill_dem & i_ren & (cpu_blk == fill_blk);

    wire upd_en = fill_now | st_we | ld_hit;

    assign upd_idx = flushing ? fl_set   :
                     fill_now ? fill_idx : cpu_idx;
    assign upd_way = fill_now ? repl_way : hit_way;
    assign vway    = flushing ? fl_way   : repl_way;

    wire wb = (fill_now | flushing) & upd_valid[vway] & upd_dirty[vway];

    assign o_ready = i_flush  ? flush_done :
                     ~access  ? 1'b1 :
                     fill_now ? fwd_ok :
                     cpu_hit  ? 1'b1 :
                     (i_wen & ~busy);

    // ------------------------------------------------------------------
    // Ways: storage and per-way lookups
    // ------------------------------------------------------------------
    wire [NUM_WAYS*LINE_W-1:0]       cpu_data_all;
    wire [NUM_WAYS*LINE_W-1:0]       upd_data_all;
    wire [(NUM_WAYS+1)*WAY_W-1:0]    hw_chain;     // hit way encoder
    wire [NUM_WAYS:0]                inv_found;    // first invalid way encoder
    wire [(NUM_WAYS+1)*WAY_W-1:0]    inv_chain;
    wire [(NUM_WAYS+1)*TAG_BITS-1:0] vt_chain;     // victim tag mux

    assign hw_chain[WAY_W-1:0]     = {WAY_W{1'b0}};
    assign inv_found[0]            = 1'b0;
    assign inv_chain[WAY_W-1:0]    = {WAY_W{1'b0}};
    assign vt_chain[TAG_BITS-1:0]  = {TAG_BITS{1'b0}};

    wire [LINE_W-1:0] hit_line = cpu_data_all[{hit_way, {LZ{1'b0}}} +: LINE_W];
    wire [LINE_W-1:0] vic_line = upd_data_all[{vway, {LZ{1'b0}}} +: LINE_W];
    assign vic_tag  = vt_chain[NUM_WAYS*TAG_BITS +: TAG_BITS];
    assign hit_way  = hw_chain[NUM_WAYS*WAY_W +: WAY_W];

    // Store data merged into the hit line, and byte enables for a
    // write-through.
    wire [LINE_W-1:0]     merged;
    wire [BLOCK_SIZE-1:0] byte_en;

    genvar b;
    generate
        for (b = 0; b < BLOCK_SIZE; b = b + 1) begin : g_byte
            localparam integer BW = b / 4;
            localparam integer BL = b % 4;
            assign byte_en[b] = (cpu_word == BW[WW-1:0]) & i_mask[BL];
            assign merged[b*8 +: 8] = byte_en[b] ? i_wdata[BL*8 +: 8]
                                                 : hit_line[b*8 +: 8];
        end
    endgenerate

    genvar w;
    generate
        for (w = 0; w < NUM_WAYS; w = w + 1) begin : g_way
            localparam [WAY_W-1:0] WID = w;

            wire [NUM_SETS*LINE_W-1:0]   way_data = i_sram_data[w*NUM_SETS*LINE_W   +: NUM_SETS*LINE_W];
            wire [NUM_SETS*TAG_BITS-1:0] way_tag  = i_sram_tag [w*NUM_SETS*TAG_BITS +: NUM_SETS*TAG_BITS];
            reg  [NUM_SETS-1:0] valid_v;
            reg  [NUM_SETS-1:0] dirty_v;

            assign cpu_match[w] = valid_v[cpu_idx] & (way_tag[cpu_idx*TAG_BITS +: TAG_BITS] == cpu_tag);
            assign nl_match[w]  = valid_v[nl_idx]  & (way_tag[nl_idx*TAG_BITS  +: TAG_BITS] == nl_tag);
            assign upd_valid[w] = valid_v[upd_idx];
            assign upd_dirty[w] = dirty_v[upd_idx];

            assign cpu_data_all[w*LINE_W +: LINE_W] = way_data[{cpu_idx, {LZ{1'b0}}} +: LINE_W];
            assign upd_data_all[w*LINE_W +: LINE_W] = way_data[{upd_idx, {LZ{1'b0}}} +: LINE_W];

            assign hw_chain[(w+1)*WAY_W +: WAY_W] =
                hw_chain[w*WAY_W +: WAY_W] | (cpu_match[w] ? WID : {WAY_W{1'b0}});

            assign inv_found[w+1] = inv_found[w] | ~upd_valid[w];
            assign inv_chain[(w+1)*WAY_W +: WAY_W] =
                (~inv_found[w] & ~upd_valid[w]) ? WID : inv_chain[w*WAY_W +: WAY_W];

            assign vt_chain[(w+1)*TAG_BITS +: TAG_BITS] =
                vt_chain[w*TAG_BITS +: TAG_BITS] |
                ((vway == WID) ? way_tag[upd_idx*TAG_BITS +: TAG_BITS] : {TAG_BITS{1'b0}});

            always @(posedge i_clk) begin
                if (i_rst) begin
                    valid_v <= {NUM_SETS{1'b0}};
                    dirty_v <= {NUM_SETS{1'b0}};
                end else begin
                    // Fill: block from memory into the victim way, clean.
                    if (fill_now && (vway == WID)) begin
                        valid_v[upd_idx] <= 1'b1;
                        dirty_v[upd_idx] <= 1'b0;
                    end
                    // Store hit: update the line, mark dirty.
                    if (st_we && (hit_way == WID)) begin
                        dirty_v[cpu_idx] <= 1'b1;
                    end
                    // Flush: line has been written back, now clean.
                    if (flushing && (vway == WID))
                        dirty_v[upd_idx] <= 1'b0;
                end
            end
        end
    endgenerate

    wire             any_inv   = inv_found[NUM_WAYS];
    wire [WAY_W-1:0] first_inv = inv_chain[NUM_WAYS*WAY_W +: WAY_W];
    wire [WAY_W-1:0] pol_way;   // victim chosen by the replacement policy

    assign repl_way = any_inv ? first_inv : pol_way;
    // sram
    wire [LINE_IDX_W-1:0] fill_entry;
    wire [LINE_IDX_W-1:0] hit_entry;

    generate
        if (NUM_WAYS == 1) begin : g_addr_dm
            assign fill_entry = upd_idx;
            assign hit_entry  = cpu_idx;
        end else if (IDX_BITS == 0) begin : g_addr_fa
            assign fill_entry = vway;
            assign hit_entry  = hit_way;
        end else begin : g_addr_sa
            assign fill_entry = {vway, upd_idx};
            assign hit_entry  = {hit_way, cpu_idx};
        end
    endgenerate

    assign o_sram_data_we    = ~i_rst & (fill_now | st_we);
    assign o_sram_data_waddr = fill_now ? fill_entry : hit_entry;
    assign o_sram_data_wdata = fill_now ? i_mem_rd_data : merged;

    assign o_sram_tag_we     = ~i_rst & fill_now;
    assign o_sram_tag_waddr  = fill_entry;
    assign o_sram_tag_wdata  = fill_tag;

    // ------------------------------------------------------------------
    // Replacement policy
    // ------------------------------------------------------------------
    generate
        if (NUM_WAYS == 1) begin : g_dm
            // Direct mapped: only one place to go.
            assign pol_way = 1'b0;

        end else if (EVICT_POLICY == 0) begin : g_lru
            // True LRU with an age per way (0 = MRU, NUM_WAYS-1 = LRU).
            // On an access to way k, every way younger than k ages by one
            // and k becomes 0, so the valid ways always hold a permutation.
            // Invalid ways are treated as oldest, so no reset is needed.
            localparam [WAY_W-1:0] MAXA = NUM_WAYS - 1;

            wire [(NUM_WAYS+1)*WAY_W-1:0] ak_chain;   // age of upd_way
            wire [(NUM_WAYS+1)*WAY_W-1:0] lv_chain;   // way with age MAXA
            assign ak_chain[WAY_W-1:0] = {WAY_W{1'b0}};
            assign lv_chain[WAY_W-1:0] = {WAY_W{1'b0}};
            wire [WAY_W-1:0] ak = ak_chain[NUM_WAYS*WAY_W +: WAY_W];
            assign pol_way = lv_chain[NUM_WAYS*WAY_W +: WAY_W];

            genvar a;
            //changed for sram
            for (a = 0; a < NUM_WAYS; a = a + 1) begin : g_age
                localparam [WAY_W-1:0] AID = a;
                reg  [NUM_SETS*WAY_W-1:0] age_vec;
                wire [WAY_W-1:0] age = upd_valid[a] ? age_vec[upd_idx*WAY_W +: WAY_W] : MAXA;
                wire [WAY_W-1:0] new_age = (upd_way == AID) ? {WAY_W{1'b0}} :
                                           (age < ak)       ? age + 1'b1 : age;

                assign ak_chain[(a+1)*WAY_W +: WAY_W] =
                    ak_chain[a*WAY_W +: WAY_W] | ((upd_way == AID) ? age : {WAY_W{1'b0}});
                assign lv_chain[(a+1)*WAY_W +: WAY_W] =
                    lv_chain[a*WAY_W +: WAY_W] | ((age == MAXA) ? AID : {WAY_W{1'b0}});

                always @(posedge i_clk) begin
                    if (i_rst) begin
                        age_vec <= {(NUM_SETS*WAY_W){1'b0}};
                    end else if (upd_en) begin
                        age_vec[upd_idx*WAY_W +: WAY_W] <= new_age;
                    end
                end
            end

        end else begin : g_plru
            // Tree PLRU. Node i (1 .. P-1) has children 2i and 2i+1; leaves
            // P .. 2P-1 are ways 0 .. P-1. A bit of 0 points left (to the
            // LRU side), 1 points right. For a way count that is not a power
            // of two, branches with no real way under them are never taken.
            localparam PL = WAY_W;
            localparam P  = 2 ** PL;

            reg  [NUM_SETS*P-1:0] tree;
            wire [P-1:0] ts = tree[{upd_idx, {PL{1'b0}}} +: P];
            wire [P-1:0] eff;     // tree bits with impossible branches masked
            wire [P-1:0] nts;     // tree after the access to upd_way
            assign eff[0] = 1'b0;
            assign nts[0] = 1'b0;

            genvar t;
            for (t = 1; t < P; t = t + 1) begin : g_node
                localparam integer D  = $clog2(t + 1) - 1;                  // depth
                localparam integer FL = (2*t + 1) * (2 ** (PL - D - 1)) - P; // first leaf, right child
                assign eff[t] = (FL < NUM_WAYS) ? ts[t] : 1'b0;
                if (D == 0) begin : g_root
                    assign nts[t] = ~upd_way[PL-1];
                end else begin : g_inner
                    assign nts[t] = (upd_way[PL-1:PL-D] == (t - 2**D)) ?
                                    ~upd_way[PL-1-D] : ts[t];
                end
            end

            // Walk the tree from the root to a leaf.
            wire [(PL+1)*(PL+1)-1:0] nd;
            assign nd[PL:0] = {{PL{1'b0}}, 1'b1};
            genvar l;
            for (l = 0; l < PL; l = l + 1) begin : g_lvl
                wire [PL:0] cur = nd[l*(PL+1) +: PL+1];
                assign nd[(l+1)*(PL+1) +: PL+1] = {cur[PL-1:0], eff[cur]};
            end
            assign pol_way = nd[PL*(PL+1) +: PL];

            always @(posedge i_clk) begin
                if (i_rst)
                    tree <= {(NUM_SETS*P){1'b0}};
                else if (upd_en)
                    tree[{upd_idx, {PL{1'b0}}} +: P] <= nts;
            end
        end
    endgenerate

    // ------------------------------------------------------------------
    // Controller registers
    // ------------------------------------------------------------------
    always @(posedge i_clk) begin
        if (i_rst) begin
            dem_out    <= 1'b0;
            dem_blk    <= {BLK_BITS{1'b0}};
            pf_issue   <= 1'b0;
            pf_out     <= 1'b0;
            pf_blk     <= {BLK_BITS{1'b0}};
            flush_done <= 1'b0;
            fl_set     <= {IDX_W{1'b0}};
            fl_way     <= {WAY_W{1'b0}};
        end else begin
            // Demand read
            if (ld_miss) begin
                dem_out <= 1'b1;
                dem_blk <= cpu_blk;
            end else if (fill_dem) begin
                dem_out <= 1'b0;
            end

            // Prefetch queue: queued with the demand, sent the next cycle.
            if (pf_want) begin
                pf_issue <= 1'b1;
                pf_blk   <= nl_blk;
            end else if (pf_issue) begin
                pf_issue <= 1'b0;
                pf_out   <= 1'b1;
            end
            if (fill_now & ~dem_out)
                pf_out <= 1'b0;

            // Flush sweep over every (set, way)
            if (flushing) begin
                if (fl_way == LAST_WAY) begin
                    fl_way <= {WAY_W{1'b0}};
                    if (fl_set == LAST_SET)
                        flush_done <= 1'b1;
                    else
                        fl_set <= fl_set + 1'b1;
                end else begin
                    fl_way <= fl_way + 1'b1;
                end
            end
        end
    end

    // ------------------------------------------------------------------
    // Outputs
    // ------------------------------------------------------------------
    assign o_rdata = fill_now ? i_mem_rd_data[{cpu_word, 5'b0} +: 32]
                              : hit_line[{cpu_word, 5'b0} +: 32];

    assign o_mem_rd      = ld_miss | pf_issue;
    assign o_mem_rd_addr = pf_issue ? {pf_blk,  {OFF_BITS{1'b0}}}
                                    : {cpu_blk, {OFF_BITS{1'b0}}};

    assign o_mem_wr      = wb | st_through;
    assign o_mem_wr_addr = wb ? vic_addr : {cpu_blk, {OFF_BITS{1'b0}}};
    assign o_mem_wr_data = wb ? vic_line : {WORDS{i_wdata}};
    assign o_mem_wr_be   = wb ? {BLOCK_SIZE{1'b1}} : byte_en;

endmodule

`default_nettype wire