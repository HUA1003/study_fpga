module uart_ctrl
#(
	parameter	CLK_FREQ	=	10_000_000,			//系统时钟频率
	parameter	UART_BPS	=	9600				//串口波特率
)
(
    input clk,
    input rst_n,
    input rx,

    input [15:0] tx_dataA,

    input data_vld,

    output tx
);

localparam	BPS_CNT	=	CLK_FREQ/UART_BPS;//当前波特率需要系统时钟计数BPS_CNT次

reg [7:0] tx_data;
reg uart_en;
reg [7:0] xor_sum;
reg  done_16;
wire uart_tx_busy;
wire tx_done;

wire uart_rx_busy;
wire rx_done;
wire [7:0] rx_data;

UART_TX
#(
	.CLK_FREQ(CLK_FREQ),		//系统时钟频率
	.UART_BPS(UART_BPS)			//串口波特率
)
u_uart_tx(
	.clk(clk),
	.rst_n(rst_n),
	
	.tx_data(tx_data),			//待发送数据
	.tx_en(uart_en),			//发送使能信号
	.uart_tx_busy(uart_tx_busy),//发送忙碌标志信号
    .tx_done(tx_done),
	.tx(tx)			//UART数据发送端口
);

UART_RX
#(
	.CLK_FREQ(CLK_FREQ),		//系统时钟频率
	.UART_BPS(UART_BPS)			//串口波特率
)
u_uart_rx(
	.clk(clk),
	.rst_n(rst_n),
	
	.rx(rx),
	.uart_rx_busy(uart_rx_busy),
	.rx_done(rx_done),
	.rx_data(rx_data)
);

reg [2:0] tx_state;
localparam
    S0_IDLE     = 3'd0,
    S1_SEND_AA  = 3'd1,
    S2_SEND_LEN = 3'd2,
    S3_SEND_TEMP= 3'd3,
    S4_SEND_HUMI= 3'd4,
    S5_SEND_CRC = 3'd5,
    S6_FRAME_DONE=3'd6;

reg [15:0] tx_dataA_reg;
always @(posedge clk or negedge rst_n)
begin
    if(!rst_n)
        tx_dataA_reg <= 0;
    else if(rx_done)
        tx_dataA_reg <= tx_dataA;
    else
        tx_dataA_reg <= tx_dataA_reg;
end

always@(posedge clk or negedge rst_n)begin 
    if(!rst_n)begin
        tx_state <= S0_IDLE;
        uart_en <= 0;
        tx_data <= 0;
        done_16 <= 0;
        xor_sum <= 0;
    end
    else  begin
        done_16 <= 0;
        uart_en <= 0;
        case(tx_state)
            S0_IDLE:begin               
                if(rx_done && rx_data == 8'd12 && !uart_tx_busy)begin
                    tx_state <= S1_SEND_AA;
                    uart_en <= 1;
                    tx_data <= 8'hAA;
                end
            end
            S1_SEND_AA:begin
                if(tx_done)begin
                    xor_sum <= 8'hAA;
                    tx_state <= S2_SEND_LEN; 
                    uart_en <= 1;
                    tx_data <= 8'h02;
                end
            end
            S2_SEND_LEN:begin                
                if(tx_done)begin
                    xor_sum <= xor_sum ^ 8'h02;
                    tx_state <= S3_SEND_TEMP;
                    uart_en <= 1;
                    tx_data <= tx_dataA_reg[15:8];
                end
            end
            S3_SEND_TEMP:begin
                if(tx_done)begin
                    xor_sum <= xor_sum ^ tx_dataA_reg[15:8];
                    tx_state <= S4_SEND_HUMI;
                    uart_en <= 1;
                    tx_data <= tx_dataA_reg[7:0];
                end
            end
            S4_SEND_HUMI:begin
                if(tx_done)begin
                    xor_sum <= xor_sum ^ tx_dataA_reg[7:0];
                    tx_state <= S5_SEND_CRC;
                    uart_en <= 1; 
                end
            end
            S5_SEND_CRC:begin
                tx_data <= xor_sum;
                if(tx_done)begin
                    tx_state <= S6_FRAME_DONE;
                end
            end
            S6_FRAME_DONE:begin
                done_16 <= 1;
                uart_en <= 0;
                xor_sum <= 0;
                tx_state <= S0_IDLE;
            end
            default:begin
                uart_en <= 0;
                tx_state <= S0_IDLE;
            end
        endcase
    end
end

endmodule
