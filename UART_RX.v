module UART_RX
#(
	parameter	CLK_FREQ	=	10_000_000,			//系统时钟频率
	parameter	UART_BPS	=	9600				//串口波特率
)
(
	input				clk,
	input				rst_n,
	
	input				rx,
	output				uart_rx_busy,
	output reg			rx_done,
	output reg [7:0]	rx_data
);

localparam	BPS_CNT	=	CLK_FREQ/UART_BPS;//当前波特率需要系统时钟计数BPS_CNT次

reg			rx_r1;
reg			rx_r2;
reg [15:0]	clk_cnt;
reg [3:0]	rx_bit_cnt;
reg [7:0]	rx_data_r;
reg			rx_flag;
reg			bit_flag;
reg			rx_done_r;


assign	uart_rx_busy	=	rx_flag;
wire	rx_start;
//rx_start:接收开始信号
assign	rx_start	=	rx_r2 && !rx_r1;//下降沿检测
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
	begin
		rx_r1	<=	1'b1;
		rx_r2	<=	1'b1;
	end
	else
	begin
		rx_r1	<=	rx;
		rx_r2	<=	rx_r1;
	end
end

//rx_flag:接收过程标志位
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		rx_flag	<=	1'b0;
	else if(rx_start)
		rx_flag	<=	1'b1;
	else if(rx_bit_cnt == 4'd8 && bit_flag == 1'b1)
		rx_flag	<=	1'b0;
	else
		rx_flag	<=	rx_flag;
end

//clk_cnt：系统时钟计数器
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		clk_cnt	<=	16'd0;
	else if(clk_cnt == BPS_CNT - 1'b1)
		clk_cnt	<=	16'd0;
	else if(rx_flag)
		clk_cnt	<=	clk_cnt + 1'b1;
	else
		clk_cnt	<=	16'd0;
end

//bit_flag:接收过程标志位
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		bit_flag	<=	1'b0;
	else if(clk_cnt == BPS_CNT/2 - 1'b1)
		bit_flag	<=	1'b1;
	else
		bit_flag	<=	1'b0;
end

//rx_bit_cnt:接收完成标志位
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		rx_bit_cnt	<=	4'd0;
	else if((rx_bit_cnt == 4'd8) && (bit_flag == 1'b1))
		rx_bit_cnt	<=	4'd0;
	else if(bit_flag == 1'b1)
		rx_bit_cnt	<=	rx_bit_cnt + 1'b1;
	else
		rx_bit_cnt	<=	rx_bit_cnt;
end

//rx_data_r:输入数据进行移位
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		rx_data_r	<=	8'd0;
	else if((rx_bit_cnt >= 4'd1) &&(rx_bit_cnt <= 4'd8) && (bit_flag == 1'b1))
		rx_data_r	<=	{rx_r2 , rx_data_r[7:1]};
	else
		rx_data_r	<=	rx_data_r;
end

//rx_done_r:接收完成标志位
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		rx_done_r	<=	1'b0;
	else if((rx_bit_cnt == 4'd8) && (bit_flag == 1'b1))
		rx_done_r	<=	1'b1;
	else
		rx_done_r	<=	1'b0;
end

//rx_data:输出完整的8位有效数据
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		rx_data	<=	8'd0;
	else if(rx_done_r)
		rx_data	<=	rx_data_r;
	else
		rx_data	<=	rx_data;
end

//rx_done:接收完成标志位
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		rx_done	<=	1'b0;
	else
		rx_done	<=	rx_done_r;
end

endmodule