module UART_TX
#(
	parameter	CLK_FREQ	=	10_000_000,			//系统时钟频率
	parameter	UART_BPS	=	9600				//串口波特率
)
(
	input					clk,
	input					rst_n,
	
	input			[7:0]	tx_data,			//待发送数据
	input					tx_en,				//发送使能信号
	output					uart_tx_busy,		//发送忙碌标志信号
    output               	tx_done,
	output	reg				tx			//UART数据发送端口
	
);

localparam	BPS_CNT	=	CLK_FREQ/UART_BPS;//当前波特率需要系统时钟计数BPS_CNT次


reg  [15:0]	clk_cnt;			//系统时钟计数器
reg  [3:0]	tx_bit_cnt;		//发送数据位计数器
reg			tx_flag;			//发送过程标志位
reg			bit_flag;

reg			tx_en_r1;
reg			tx_en_r2;
//tx_start:串口数据开始发送信号,捕获tx_en上升沿
wire		tx_start;
always @(posedge clk	or negedge rst_n)
begin
	if(!rst_n)
	begin
		tx_en_r1	<=	1'b0;
		tx_en_r2	<=	1'b0;	
	end
	else
	begin
		tx_en_r1	<=	tx_en;
		tx_en_r2	<=	tx_en_r1;
	end
end
assign	tx_start	=	!tx_en_r2 && tx_en_r1;

//tx_flag:接收过程标志信号
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		tx_flag	<=	1'b0;
	else if(tx_start)
		tx_flag	<=	1'b1;
	else if(tx_bit_cnt == 4'd9 && clk_cnt == BPS_CNT - 1'b1)
		tx_flag <=	1'b0;
	else
		tx_flag	<=	tx_flag;		
end
//uart_tx_busy:串口发送忙碌状态
assign	uart_tx_busy	=	tx_flag;

//clk_cnt:系统时钟计数器
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		clk_cnt	<=	16'd0;
	else if(tx_flag == 1'b0 ||clk_cnt == BPS_CNT - 1'b1)//tx_flag == 1'b0 || 
		clk_cnt	<=	16'd0;
	else if(tx_flag)
		clk_cnt	<=	clk_cnt + 1'b1;
	else
		clk_cnt	<=	16'd0;
end

//bit_flag：当clk_cnt计数器计数到1时让bit_flag拉高一个时钟的高电平
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		bit_flag	<=	1'b0;
	else if(clk_cnt == 16'd1)
		bit_flag 	<=	 1'b1;
	else 
		bit_flag	<=	1'b0;
end

//tx_bit_cnt：发送数据位计数器
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		tx_bit_cnt	<=	4'd0;
	else if((tx_bit_cnt == 4'd9) && (bit_flag == 1'b1))
		tx_bit_cnt	<=	4'd0;
	else if(bit_flag && tx_flag)
		tx_bit_cnt	<=	tx_bit_cnt + 1'b1;
	else 
		tx_bit_cnt	<=	tx_bit_cnt;
end	

//tx:根据发送数据计数器来给uart发送端口赋值
always @(posedge clk or negedge rst_n)
begin
	if(!rst_n)
		tx	<=	1'b1;
	else	if(bit_flag == 1'b1)
	begin
		case(tx_bit_cnt)
			4'd0:tx	<=	1'b0;				//发送起始位
			4'd1:tx	<=	tx_data[0];		//发送数据低位
			4'd2:tx	<=	tx_data[1];
			4'd3:tx	<=	tx_data[2];
			4'd4:tx	<=	tx_data[3];
			4'd5:tx	<=	tx_data[4];
			4'd6:tx	<=	tx_data[5];
			4'd7:tx	<=	tx_data[6];
			4'd8:tx	<=	tx_data[7];
			4'd9:tx	<=	1'b1;//停止位
			//4'd10:tx <=	 1'b1;
			default:tx <= 1'b1;
		endcase
	end
	else
		tx	<=	tx;
end

// reg tx_done_r;
// always @(posedge clk or negedge rst_n)
// begin
//     if(!rst_n)begin
//         tx_done_r <= 0;
//         tx_done <= 0;
//     end
//      begin
//         tx_done_r <= ();
//         tx_done <= tx_done_r;
//     end
// end

reg tx_flag_r1;
reg tx_flag_r2;
always @(posedge clk	or negedge rst_n)
begin
	if(!rst_n)
	begin
		tx_flag_r1	<=	1'b0;
		tx_flag_r2	<=	1'b0;	
	end
	else
	begin
		tx_flag_r1	<=	tx_flag;
		tx_flag_r2	<=	tx_flag_r1;
	end
end
assign	tx_done	=	tx_flag_r2 && !tx_flag_r1;

endmodule