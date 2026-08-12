module CONTROL 
(
    input       clk_10,
    input       rst_n,
    output   reg    dri_clk,

    input       start_sync,     // 启动采集信号（高有效）

    input               i2c_done,       // I2C 操作完成标志
    input       [15:0]  i2c_data_r0,     // I2C 读出的数据（温湿度值）
    input       [15:0]  i2c_data_r1,     // I2C 读出的数据（温湿度值）
    //input       wait_done,
    output reg          i2c_exec,       // I2C 触发信号
    output reg  [7:0]   i2c_addr,       // I2C 寄存器地址
    output reg  [15:0]  i2c_data_w,     // I2C 写入数据
    output reg          i2c_rh_wl,      // I2C 读写控制，1读
    output reg          readall_en,

    output reg [15:0] temp_data,
    output reg [15:0] humi_data,
    output reg data_vld
);

localparam  IDLE            =6'b00_0001;
localparam  S_CFG           =6'b00_0010;
//localparam  READ_T          =6'b00_0100;
//localparam  READ_H          =6'b00_1000;
localparam  READ_ALL        =6'b01_0000;
localparam  DELAY_WAIT      =6'b10_0000;

reg [5:0]   cur_state;        // 状态机当前状态

//生成I2C的SCL的四倍频率的驱动时钟用于驱动i2c的操作
reg    [5:0]  	clk_cnt   ; //分频时钟计数
localparam  clk_divide = 50;
always @(posedge clk_10 or negedge rst_n) begin
    if(!rst_n) begin
        dri_clk <=  1'b0;
        clk_cnt <= 6'd0;
    end
    else if(clk_cnt == (clk_divide - 1)) begin
        clk_cnt <= 6'd0;
        dri_clk <= ~dri_clk;
    end
    else
        clk_cnt <= clk_cnt + 10'b1;
end

reg c_ex;
reg c_start;
always @(posedge dri_clk or negedge rst_n)begin //将开始信号改变为一个时钟周期，每次只读一次 
	if(!rst_n)begin
		c_ex <=1'b0;
		c_start <=1'b0;
	end
	else begin
		c_ex <=i2c_done;
		if(i2c_done ==1'b1 && c_ex ==1'b0)begin
			c_start <=1'b1;
		end
		else begin
			c_start <=1'b0;
		end
	end
end

reg [15:0] delay_cnt;
localparam DELAY_TIME = 16'd1500;

//主状态机
always @(posedge dri_clk  or negedge rst_n) begin
    if(!rst_n) begin
        cur_state <= IDLE;
        i2c_exec  <= 0;
        i2c_rh_wl <= 1'b0;
        i2c_addr  <= 8'h02;
        i2c_data_w<= 16'h1000;
        temp_data <= 0;
        humi_data <= 0;
        data_vld  <= 0;
        readall_en <= 0;
        delay_cnt  <= 0;
    end
    else begin
        if(cur_state == DELAY_WAIT) begin
            if(delay_cnt < DELAY_TIME)
                delay_cnt <= delay_cnt + 1'b1;
            else
                delay_cnt <= 16'd0;
        end
        else begin
            delay_cnt <= 16'd0; // 非延时状态计数器清零
        end

        case(cur_state)
            IDLE: begin
                data_vld <=1'b0;
                i2c_exec <= 0;
                if(start_sync) begin    
                    cur_state <= S_CFG;    
                    i2c_addr    <= 8'h02;
                    i2c_data_w  <= 16'h1000;
                    i2c_rh_wl   <= 1'b0;
                    i2c_exec    <= 1'b1;
                    readall_en <= 0;
                end 
                else begin
                    cur_state <= IDLE;
                    i2c_exec    <= 1'b0;
                end
            end
            S_CFG: begin
                i2c_exec  <= 1'b0;
                i2c_rh_wl <= 1'b0;
                readall_en <= 0;
                if(c_start) begin
                    cur_state <= READ_ALL;
                    i2c_exec  <= 1;
                end
                else begin
                    cur_state <= S_CFG;
                end 
            end
            // READ_T: begin
            //     i2c_exec  <= 0;
            //     i2c_addr  <= 8'h00;
            //     i2c_rh_wl <= 1;
            //     if(c_start)begin
            //         temp_data <= i2c_data_r0;
            //         //i2c_rh_wl <= 1'b0;
            //         cur_state <= IDLE;
            //         //i2c_exec  <= 1;
            //         data_vld <= 1;
            //     end 
            //     else begin
            //         cur_state <= READ_T;
            //     end
            // end
            // READ_H: begin
            //     i2c_exec   <= 0;
            //     i2c_addr  <= 8'h01;
            //     i2c_rh_wl <= 1'b1;
            //     if(c_start) begin
            //         humi_data <= i2c_data_r0;   
            //         cur_state <= IDLE;
            //         data_vld <=1;
            //     end               
            // end
            READ_ALL: begin
                i2c_exec <= 0;
                i2c_addr <= 8'h00;
                i2c_rh_wl <= 1;
                readall_en <= 1;
                if(c_start)begin
                    i2c_exec <= 0;
                    temp_data <= i2c_data_r0;
                    humi_data <= i2c_data_r1;
                    data_vld  <= 1;
                    cur_state <= DELAY_WAIT;
                end
                else begin
                    cur_state <= READ_ALL;
                end
            end
            DELAY_WAIT: begin
                data_vld <= 1'b0; // 延时期间拉低有效标志
                if(delay_cnt >= DELAY_TIME) begin
                    cur_state <= IDLE;
                end
                else begin
                    cur_state <= DELAY_WAIT;
                end
            end
            default : cur_state <= IDLE;
        endcase
    end
end
endmodule