module HDC1080_top
(
    input clk_10,
    input locked,
    input sda_in,        //SDA输入信号
    output sda_out,       //SDA输出信号
    output sda_oe,
    output scl,
    output tx,
    input rx
);

wire            i2c_exec;
wire            i2c_rh_wl;
wire [7:0]      i2c_addr;
wire [15:0]     i2c_data_w;
wire [15:0]     i2c_data_r0;
wire [15:0]     i2c_data_r1;
wire            i2c_done;
wire            readall_en;

wire [15:0] temp_data;
wire [15:0] humi_data;
wire  data_vld;

HDC1080_IIC u_IIC
(
    .clk_10      (clk_10),
    .rst_n      (locked),  
    .i2c_exec   (i2c_exec),
    .slave_addr (7'h40),
    .i2c_rh_wl  (i2c_rh_wl),
    .readall_en (readall_en),
    .i2c_addr   (i2c_addr),
    .i2c_data_w (i2c_data_w),
    .i2c_data_r0 (i2c_data_r0),
    .i2c_data_r1 (i2c_data_r1),
    .i2c_done   (i2c_done),
    .dri_clk    (dri_clk),
    .scl        (scl),
    .sda_in     (sda_in),
    .sda_out    (sda_out),
    .sda_oe     (sda_oe)
);

CONTROL u_control 
(
    .clk_10         (clk_10),
    .rst_n          (locked),        // 复位信号
    .dri_clk        (dri_clk),

    .start_sync     (1'b1),   // 启动采集信号

    .i2c_done       (i2c_done),     // I2C 操作完成
    .i2c_data_r0     (i2c_data_r0),  // I2C 读出数据
    .i2c_data_r1     (i2c_data_r1),  // I2C 读出数据

    .i2c_exec       (i2c_exec),     // I2C 触发信号
    .i2c_addr       (i2c_addr),     // I2C 寄存器地址
    .i2c_data_w     (i2c_data_w),   // I2C 写入数据
    .i2c_rh_wl      (i2c_rh_wl),    // I2C 读写控制
    .readall_en     (readall_en),

    .temp_data      (temp_data),    // 输出温度数据
    .humi_data      (humi_data),    // 输出湿度数据
    .data_vld       (data_vld)      // 数据有效标志
);

// HDC1080 原始数据 → 真实温湿度
// 输出：真实温湿度   
reg   [31:0] temp_rel;      // 温度
reg   [31:0] humi_rel;      // 湿度
always @(posedge clk_10 or negedge locked) begin
    if(!locked) begin
        temp_rel <= 0;
        humi_rel <= 0;
    end
    else if(data_vld) begin
        // -------- 温度计算 --------
        // T = -40 + 165 * (temperature / 65535)
        temp_rel <= (temp_data * 16'd165)/16'd65535 - 16'd40;
        // -------- 湿度计算 --------
        // H = 100 * (humidity / 65535)
        humi_rel <= (humi_data * 16'd100) / 16'd65535;        
    end
end

wire [7:0] tx_temp;
assign tx_temp = temp_rel[7:0];
wire [7:0] tx_humi;
assign tx_humi = humi_rel[7:0];

parameter  	CLK_FREQ    =   10_000_000 ;   //时钟频率
parameter   UART_BPS    =   9600       ;   //比特率

uart_ctrl
#(
	.CLK_FREQ(CLK_FREQ),		//系统时钟频率
	.UART_BPS(UART_BPS)			//串口波特率
)
u_ctrl
(
    .clk(clk_10),
    .rst_n(locked),
    .rx(rx),
    .tx_dataA({tx_temp,tx_humi}),
    .data_vld(data_vld),
    .tx(tx)	
);

endmodule
