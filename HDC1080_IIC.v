module HDC1080_IIC
(                                                            
    input                clk_10        ,    
    input                rst_n      ,   
    //i2c interface                      
    input                i2c_exec   ,  //I2C触发执行信号
	input        [6:0]   slave_addr ,  //从机地址
    input                i2c_rh_wl  ,  //I2C读写控制信号
    input        [7:0]   i2c_addr   ,  //I2C器件内地址
    input        [15:0]  i2c_data_w ,  //I2C要写的数据
    input                readall_en ,

    output  reg  [15:0]  i2c_data_r0 ,  //I2C读出的数据
    output  reg  [15:0]  i2c_data_r1 , 
    output  reg          i2c_done   ,  //I2C一次操作完成

    input             dri_clk,

    output  reg          scl        ,  //I2C的SCL时钟信号
    input                sda_in,        //SDA输入信号
    output  reg          sda_out,       //SDA输出信号
    output  reg          sda_oe        //I2C数据(SDA)方向控制
 );

//localparam define
localparam  st_idle    	 	= 13'b0_0000_0000_0001; //空闲状态
localparam  st_sladdr   	= 13'b0_0000_0000_0010; //发送器件地址(slave address)
localparam  st_addr8    	= 13'b0_0000_0000_0100; //发送8位字地址
localparam  st_data_wr16 	= 13'b0_0000_0000_1000; //写数据(15:8 bit)
localparam  st_data_wr8  	= 13'b0_0000_0001_0000; //写数据(7:0 bit)
localparam	pointer_set		= 13'b0_0000_0010_0000;//设置读出寄存器
localparam  WAIT_T0         = 13'b0_0000_0100_0000;
localparam  re_sladdr       = 13'b0_0000_1000_0000;//重新发地址
localparam  st_data_rd16  	= 13'b0_0001_0000_0000; //读高8
localparam  st_data_rd8  	= 13'b0_0010_0000_0000; //读数据(8 bit)
localparam  add_rd16        = 13'b0_0100_0000_0000;
localparam  add_rd8         = 13'b0_1000_0000_0000;
localparam  st_stop     	= 13'b1_0000_0000_0000; //结束I2C操作

//reg define
reg            	st_done   ; //状态结束
reg    [5:0]  	cnt       ; //计数

reg    [12:0]  	cur_state ; //状态机当前状态
reg    [12:0]  	next_state; //状态机下一状态

reg    [7:0]  	addr_t    ; //地址
reg    [15:0]  	data_r0    ; //读取的数据0
reg    [15:0]  	data_r1    ; //读取的数据1

reg    [15:0]  	data_wr_t ; //I2C需写的数据的临时寄存

reg [10:0] delay_c;          // 内部延时计数器
localparam DELAY_1 = 2000; 

// //计数使能延时
// reg    [9:0]  	cnt_dri   ; //分频时钟计数
// localparam  clk_divide = 5;
// reg dri_en;
// always @(posedge clk_10 or negedge rst_n) begin
//     if(!rst_n) begin
//         dri_en <=  1'b0;
//         cnt_dri <= 10'd0;
//     end
//     else if(cnt_dri == (clk_divide - 1)) begin
//         cnt_dri <= 10'd0;
//         dri_en <= 1;
//     end
//     else begin
//         cnt_dri <= cnt_dri + 10'b1;
//         dri_en <= 0;
//     end
// end

//边沿检测
reg i2c_exec1;
reg i2c_start;
always @(posedge dri_clk or negedge rst_n)begin 
	if(!rst_n)begin
		i2c_exec1 <=1'b0;
		i2c_start <=1'b0;
	end
	else begin
		i2c_exec1 <=i2c_exec;
		if(i2c_exec ==1'b1 && i2c_exec1 ==1'b0)begin
			i2c_start <=1'b1;
		end
		else begin
			i2c_start <=1'b0;
		end
	end
end

//(三段式状态机)时序描述状态转移 
always @(posedge dri_clk or negedge rst_n) begin   
    if(!rst_n)
        cur_state <= st_idle;
    else 
        cur_state <= next_state;
end

//组合逻辑判断状态转移条件
always @(*) begin
    next_state = st_idle;
    case(cur_state)
        st_idle: begin                          //空闲状态
           if(i2c_start) begin
               next_state = st_sladdr;
           end
           else
               next_state = st_idle;
        end
        st_sladdr: begin
            if(st_done) begin
				if(i2c_rh_wl==1'b0)               //读写判断、设置寄存器
					next_state = st_addr8;
				else if(i2c_rh_wl==1'b1)
					next_state =pointer_set;
				else
					next_state =st_sladdr;
            end
            else
                next_state = st_sladdr;
        end
        st_addr8: begin                           //8位字地址
            if(st_done) begin
				next_state = st_data_wr16;
            end
            else begin
                next_state = st_addr8;
            end
        end
        st_data_wr16: begin                       //写数据(高8 bit)
            if(st_done)
                next_state = st_data_wr8;
            else
                next_state = st_data_wr16;
        end
        st_data_wr8: begin                       //写数据(低8 bit)
            if(st_done)
                next_state = st_stop;
            else
                next_state = st_data_wr8;
        end		
        pointer_set: begin                         //设置要读出的寄存器
            if(st_done) begin
				next_state = WAIT_T0;
            end
            else begin
                next_state = pointer_set;
            end
        end
        WAIT_T0 :begin
            if(st_done) begin
				next_state = re_sladdr;
            end
            else begin
                next_state = WAIT_T0;
            end
        end
		re_sladdr: begin                            //重发器件地址
            if(st_done) begin
                next_state = st_data_rd16;
            end
            else begin
                next_state = re_sladdr;
            end
        end
        st_data_rd16: begin                       //读取数据(高8 bit)
            if(st_done) begin
                next_state = st_data_rd8;
            end
            else begin
                next_state = st_data_rd16;
            end
        end
        st_data_rd8: begin                       //读取数据(低8 bit)
            if(st_done)
                if(readall_en==1'b1)               //判断读几个字节
					next_state = add_rd16;
				else if (readall_en == 1'b0)
					next_state =st_stop;
                else next_state = st_data_rd8;
            else
                next_state = st_data_rd8;
        end
        add_rd16: begin
            if(st_done) begin
                next_state = add_rd8;
            end
            else 
                next_state <= add_rd16;
        end
        add_rd8: begin
            if(st_done)
                next_state = st_stop;
            else
                next_state = add_rd8;
        end
        st_stop: begin                          //结束I2C操作
            if(st_done)
                next_state = st_idle;
            else
                next_state = st_stop;
        end
        default: next_state= st_idle;
    endcase
end

always @(posedge dri_clk or negedge rst_n) begin
    //复位初始化
    if(!rst_n) begin
        scl         <= 1'b1;
        sda_out     <= 1'b1;
        sda_oe      <= 1'b1;                          
        i2c_done    <= 1'b0;                          
        cnt         <= 0;                          
        st_done     <= 1'b0;                          
        data_r0      <= 16'd0;
        data_r1      <= 16'd0;
        //i2c_data_r0 <= 16'd0;
        //i2c_data_r1 <= 16'd0;                          
        addr_t      <= 8'd0;                          
        data_wr_t   <= 16'd0;
        delay_c     <=0;                
    end                                              
    else  begin  
        st_done <= 1'b0 ;
        cnt <= cnt + 1;                        
        case(cur_state)                              
             st_idle: begin                          //空闲状态
                scl <= 1'b1;                     
                sda_out <= 1'b1;                     
                sda_oe <= 1'b1;                     
                i2c_done<= 1'b0;
                cnt <= 0;                     
                if(i2c_start) begin                   
                    addr_t    <= i2c_addr  ;         
                    data_wr_t <= i2c_data_w;  
                end                                  
            end                                      
            st_sladdr: begin                         //写地址(器件地址和字地址)
                case(cnt)                            
                    6'd1: sda_out <= 1'b0;          //开始I2C
                    6'd3: scl <= 1'b0;              
                    6'd4: sda_out <= slave_addr[6]; //传送器件地址
                    6'd5: scl <= 1'b1;              
                    6'd7: scl <= 1'b0;              
                    6'd8: sda_out <= slave_addr[5]; 
                    6'd9: scl <= 1'b1;              
                    6'd11: scl <= 1'b0;              
                    6'd12: sda_out <= slave_addr[4]; 
                    6'd13: scl <= 1'b1;              
                    6'd15: scl <= 1'b0;              
                    6'd16: sda_out <= slave_addr[3]; 
                    6'd17: scl <= 1'b1;              
                    6'd19: scl <= 1'b0;              
                    6'd20: sda_out <= slave_addr[2]; 
                    6'd21: scl <= 1'b1;              
                    6'd23: scl <= 1'b0;              
                    6'd24: sda_out <= slave_addr[1]; 
                    6'd25: scl <= 1'b1;              
                    6'd27: scl <= 1'b0;              
                    6'd28: sda_out <= slave_addr[0]; 
                    6'd29: scl <= 1'b1;              
                    6'd31: scl <= 1'b0;              
                    6'd32: sda_out <= 1'b0;          //0:写
                    6'd33: scl <= 1'b1;              
                    6'd35: scl <= 1'b0;              
                    6'd36: begin                     
                        sda_oe <= 1'b0;             
                        sda_out <= 1'b1;                         
                    end                              
                    6'd37: scl <= 1'b1;            
                    6'd38: st_done <= 1'b1;
                    6'd39: begin                     
                        scl <= 1'b0;
                        cnt <= 0;                 
                    end                              
                    default :  ;                     
                endcase                              
            end
            st_addr8: begin                          
                case(cnt)                            
                    6'd0: begin  
                       sda_oe <= 1'b1 ;             
                       sda_out <= addr_t[7];         //字地址
                    end                              
                    6'd1: scl <= 1'b1;              
                    6'd3: scl <= 1'b0;              
                    6'd4: sda_out <= addr_t[6];     
                    6'd5: scl <= 1'b1;              
                    6'd7: scl <= 1'b0;              
                    6'd8: sda_out <= addr_t[5];     
                    6'd9: scl <= 1'b1;              
                    6'd11: scl <= 1'b0;              
                    6'd12: sda_out <= addr_t[4];     
                    6'd13: scl <= 1'b1;              
                    6'd15: scl <= 1'b0;              
                    6'd16: sda_out <= addr_t[3];     
                    6'd17: scl <= 1'b1;              
                    6'd19: scl <= 1'b0;              
                    6'd20: sda_out <= addr_t[2];     
                    6'd21: scl <= 1'b1;              
                    6'd23: scl <= 1'b0;              
                    6'd24: sda_out <= addr_t[1];     
                    6'd25: scl <= 1'b1;              
                    6'd27: scl <= 1'b0;              
                    6'd28: sda_out <= addr_t[0];     
                    6'd29: scl <= 1'b1;              
                    6'd31: scl <= 1'b0;              
                    6'd32: begin                     
                        sda_oe <= 1'b0;         
                        sda_out <= 1'b1;                    
                    end                              
                    6'd33: scl <= 1'b1;          
                    6'd34: st_done <= 1'b1; 
                    6'd35: begin                     
                        scl <= 1'b0;
                        cnt <= 0;                 
                    end                              
                    default :  ;                     
                endcase                              
            end
            st_data_wr16: begin                        //写数据(高8 bit)
                case(cnt)                            
                    6'd0: begin
                        sda_oe <= 1'b1;
                        sda_out <= data_wr_t[15];     //I2C写8位数据
                    end                              
                    6'd1: scl <= 1'b1;              
                    6'd3: scl <= 1'b0;              
                    6'd4: sda_out <= data_wr_t[14];  
                    6'd5: scl <= 1'b1;              
                    6'd7: scl <= 1'b0;              
                    6'd8: sda_out <= data_wr_t[13];  
                    6'd9: scl <= 1'b1;              
                    6'd11: scl <= 1'b0;              
                    6'd12: sda_out <= data_wr_t[12];  
                    6'd13: scl <= 1'b1;              
                    6'd15: scl <= 1'b0;              
                    6'd16: sda_out <= data_wr_t[11];  
                    6'd17: scl <= 1'b1;              
                    6'd19: scl <= 1'b0;              
                    6'd20: sda_out <= data_wr_t[10];  
                    6'd21: scl <= 1'b1;              
                    6'd23: scl <= 1'b0;              
                    6'd24: sda_out <= data_wr_t[9];  
                    6'd25: scl <= 1'b1;              
                    6'd27: scl <= 1'b0;              
                    6'd28: sda_out <= data_wr_t[8];  
                    6'd29: scl <= 1'b1;              
                    6'd31: scl <= 1'b0;              
                    6'd32: begin                     
                        sda_oe <= 1'b0;           
                        sda_out <= 1'b1;                              
                    end                              
                    6'd33: scl <= 1'b1;              
                    6'd34: st_done <= 1'b1;               
                    6'd35: begin                     
                        scl <= 1'b0;
                        cnt <= 0;                
                    end                              
                    default  :  ;                    
                endcase                              
            end
            st_data_wr8: begin                        //写数据(低8 bit)
                case(cnt)                            
                    6'd0: begin
                        sda_oe <= 1'b1;
                        sda_out <= data_wr_t[7];     //I2C写8位数据
                    end                              
                    6'd1: scl <= 1'b1;              
                    6'd3: scl <= 1'b0;              
                    6'd4: sda_out <= data_wr_t[6];  
                    6'd5: scl <= 1'b1;              
                    6'd7: scl <= 1'b0;              
                    6'd8: sda_out <= data_wr_t[5];  
                    6'd9: scl <= 1'b1;              
                    6'd11: scl <= 1'b0;              
                    6'd12: sda_out <= data_wr_t[4];  
                    6'd13: scl <= 1'b1;              
                    6'd15: scl <= 1'b0;              
                    6'd16: sda_out <= data_wr_t[3];  
                    6'd17: scl <= 1'b1;              
                    6'd19: scl <= 1'b0;              
                    6'd20: sda_out <= data_wr_t[2];  
                    6'd21: scl <= 1'b1;              
                    6'd23: scl <= 1'b0;              
                    6'd24: sda_out <= data_wr_t[1];  
                    6'd25: scl <= 1'b1;              
                    6'd27: scl <= 1'b0;              
                    6'd28: sda_out <= data_wr_t[0];  
                    6'd29: scl <= 1'b1;              
                    6'd31: scl <= 1'b0;              
                    6'd32: begin                     
                        sda_oe <= 1'b0;           
                        sda_out <= 1'b1;                              
                    end                              
                    6'd33: scl <= 1'b1;              
                    6'd34: st_done <= 1'b1;                                  
                    6'd35: begin                     
                        scl  <= 1'b0;
                        cnt <= 0;                
                    end                              
                    default  :  ;                    
                endcase                              
            end 			
            pointer_set: begin                          
                case(cnt)                            
                    6'd0: begin
                       sda_oe <= 1'b1 ;             
                       sda_out <= addr_t[7];         //字地址
                    end                              
                    6'd1: scl <= 1'b1;              
                    6'd3: scl <= 1'b0;              
                    6'd4: sda_out <= addr_t[6];     
                    6'd5: scl <= 1'b1;              
                    6'd7: scl <= 1'b0;              
                    6'd8: sda_out <= addr_t[5];     
                    6'd9: scl <= 1'b1;              
                    6'd11: scl <= 1'b0;              
                    6'd12: sda_out <= addr_t[4];     
                    6'd13: scl <= 1'b1;              
                    6'd15: scl <= 1'b0;              
                    6'd16: sda_out <= addr_t[3];     
                    6'd17: scl <= 1'b1;              
                    6'd19: scl <= 1'b0;              
                    6'd20: sda_out <= addr_t[2];     
                    6'd21: scl <= 1'b1;              
                    6'd23: scl <= 1'b0;              
                    6'd24: sda_out <= addr_t[1];     
                    6'd25: scl <= 1'b1;              
                    6'd27: scl <= 1'b0;              
                    6'd28: sda_out <= addr_t[0];     
                    6'd29: scl <= 1'b1;              
                    6'd31: scl <= 1'b0;              
                    6'd32: begin                     
                        sda_oe <= 1'b0;         
                        sda_out <= 1'b1;                    
                    end                              
                    6'd33: scl <= 1'b1;          
                    6'd34: st_done <= 1'b1;     
                    6'd35: begin                     
                        scl <= 1'b0;
                        cnt <= 0;                 
                    end                              
                    default :  ;                     
                endcase                              
            end
            WAIT_T0:begin
                if(delay_c == DELAY_1)begin
                    delay_c <= 0;
                    st_done <= 1'b1;
                    cnt <= 0;
                    sda_oe <= 1;
                end
                else
                    delay_c <= delay_c + 1'b1;
            end
	
            re_sladdr: begin
                case(cnt)
                    6'd0: begin
                        sda_oe <= 1'b1;
                        sda_out <= 1'b1;
                    end
                    6'd1: sda_out <= 1'b0;          //开始I2C
                    6'd3: scl <= 1'b0;              
                    6'd4: sda_out <= slave_addr[6]; //传送器件地址
                    6'd5: scl <= 1'b1;              
                    6'd7: scl <= 1'b0;              
                    6'd8: sda_out <= slave_addr[5]; 
                    6'd9: scl <= 1'b1;              
                    6'd11: scl <= 1'b0;              
                    6'd12: sda_out <= slave_addr[4]; 
                    6'd13: scl <= 1'b1;              
                    6'd15: scl <= 1'b0;              
                    6'd16: sda_out <= slave_addr[3]; 
                    6'd17: scl <= 1'b1;              
                    6'd19: scl <= 1'b0;              
                    6'd20: sda_out <= slave_addr[2]; 
                    6'd21: scl <= 1'b1;              
                    6'd23: scl <= 1'b0;              
                    6'd24: sda_out <= slave_addr[1]; 
                    6'd25: scl <= 1'b1;              
                    6'd27: scl <= 1'b0;              
                    6'd28: sda_out <= slave_addr[0]; 
                    6'd29: scl <= 1'b1;              
                    6'd31: scl <= 1'b0;              
                    6'd32: sda_out <= 1'b1;//1:读
                    6'd33: scl <= 1'b1;              
                    6'd35: scl <= 1'b0;              
                    6'd36: begin                     
                        sda_oe <= 1'b0;             
                        sda_out <= 1'b1;                         
                    end                              
                    6'd37: scl <= 1'b1;            
                    6'd38: st_done <= 1'b1;                                          
                    6'd39: begin                     
                        scl <= 1'b0;
                        cnt <= 0;                 
                    end                              
                    default :  ;                     
                endcase                              
            end

            st_data_rd16: begin                        //读取数据(高8 bit)
                case(cnt)
                    6'd0: begin
                        sda_oe <= 1'b0;
                    end
                    6'd1: begin
                        data_r0[15] <= sda_in;
                        scl <= 1'b1;
                    end
                    6'd3: scl  <= 1'b0;
                    6'd5: begin
                        data_r0[14] <= sda_in ;
                        scl <= 1'b1   ;
                    end
                    6'd7: scl  <= 1'b0;
                    6'd9: begin
                        data_r0[13] <= sda_in;
                        scl <= 1'b1  ;
                    end
                    6'd11: scl <= 1'b0;
                    6'd13: begin
                        data_r0[12] <= sda_in;
                        scl <= 1'b1  ;
                    end
                    6'd15: scl  <= 1'b0;
                    6'd17: begin
                        data_r0[11] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd19: scl  <= 1'b0;
                    6'd21: begin
                        data_r0[10] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd23: scl  <= 1'b0;
                    6'd25: begin
                        data_r0[9] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd27: scl  <= 1'b0;
                    6'd29: begin
                        data_r0[8] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd31: scl  <= 1'b0;
                    6'd32: begin
                        sda_oe <= 1'b1;           
                        sda_out <= 1'b0;
                    end
                    6'd33: scl     <= 1'b1;
                    6'd34: st_done <= 1'b1;         
                    6'd35: begin
                        scl <= 1'b0;
                        cnt <= 0;
                    end
                    default  :  ;
                endcase
                    //i2c_data_r0[15:8] <= data_r0[15:8]; // 更新
            end
            st_data_rd8: begin                        //读取数据(低8 bit)
                case(cnt)
                    6'd0: begin
                        sda_out <= 1;
                        sda_oe <= 1'b0;
                    end
                    6'd1: begin
                        data_r0[7] <= sda_in;
                        scl       <= 1'b1;
                    end
                    6'd3: scl  <= 1'b0;
                    6'd5: begin
                        data_r0[6] <= sda_in ;
                        scl       <= 1'b1   ;
                    end
                    6'd7: scl  <= 1'b0;
                    6'd9: begin
                        data_r0[5] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd11: scl  <= 1'b0;
                    6'd13: begin
                        data_r0[4] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd15: scl  <= 1'b0;
                    6'd17: begin
                        data_r0[3] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd19: scl  <= 1'b0;
                    6'd21: begin
                        data_r0[2] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd23: scl  <= 1'b0;
                    6'd25: begin
                        data_r0[1] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd27: scl  <= 1'b0;
                    6'd29: begin
                        data_r0[0] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd31: scl  <= 1'b0;
                    6'd32: begin
                        sda_oe <= 1'b1;
                        if(readall_en <= 1'b1)             
                            sda_out <= 1'b0;
                        else sda_out <= 1'b1;
                    end
                    6'd33: scl     <= 1'b1;
                    6'd34: st_done <= 1'b1;          
                    6'd35: begin
                        scl <= 1'b0;
                        //i2c_data_r0 <= data_r0;
                        cnt <= 0;
                    end
                    default  :  ;
                endcase
            end	
            add_rd16: begin                       
                case(cnt)
                    6'd0: begin
                        sda_oe <= 1'b0;
                    end
                    6'd1: begin
                        data_r1[15] <= sda_in;
                        scl <= 1'b1;
                    end
                    6'd3: scl  <= 1'b0;
                    6'd5: begin
                        data_r1[14] <= sda_in ;
                        scl <= 1'b1   ;
                    end
                    6'd7: scl  <= 1'b0;
                    6'd9: begin
                        data_r1[13] <= sda_in;
                        scl <= 1'b1  ;
                    end
                    6'd11: scl <= 1'b0;
                    6'd13: begin
                        data_r1[12] <= sda_in;
                        scl <= 1'b1  ;
                    end
                    6'd15: scl  <= 1'b0;
                    6'd17: begin
                        data_r1[11] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd19: scl  <= 1'b0;
                    6'd21: begin
                        data_r1[10] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd23: scl  <= 1'b0;
                    6'd25: begin
                        data_r1[9] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd27: scl  <= 1'b0;
                    6'd29: begin
                        data_r1[8] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd31: scl  <= 1'b0;
                    6'd32: begin
                        sda_oe <= 1'b1;           
                        sda_out <= 1'b0;
                    end
                    6'd33: scl     <= 1'b1;
                    6'd34: st_done <= 1'b1;         
                    6'd35: begin
                        scl <= 1'b0;
                        cnt <= 0;
                    end
                    default  :  ;
                endcase
                    //i2c_data_r1[15:8] <= data_r1[15:8]; // 更新
            end	
            add_rd8: begin                       
                case(cnt)
                    6'd0: begin
                        sda_out <= 1;
                        sda_oe <= 1'b0;
                    end
                    6'd1: begin
                        data_r1[7] <= sda_in;
                        scl       <= 1'b1;
                    end
                    6'd3: scl  <= 1'b0;
                    6'd5: begin
                        data_r1[6] <= sda_in ;
                        scl       <= 1'b1   ;
                    end
                    6'd7: scl  <= 1'b0;
                    6'd9: begin
                        data_r1[5] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd11: scl  <= 1'b0;
                    6'd13: begin
                        data_r1[4] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd15: scl  <= 1'b0;
                    6'd17: begin
                        data_r1[3] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd19: scl  <= 1'b0;
                    6'd21: begin
                        data_r1[2] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd23: scl  <= 1'b0;
                    6'd25: begin
                        data_r1[1] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd27: scl  <= 1'b0;
                    6'd29: begin
                        data_r1[0] <= sda_in;
                        scl       <= 1'b1  ;
                    end
                    6'd31: scl  <= 1'b0;
                    6'd32: begin
                        sda_oe <= 1'b1;
                        sda_out <= 1'b1;
                    end
                    6'd33: scl     <= 1'b1;
                    6'd34: st_done <= 1'b1;          
                    6'd35: begin
                        scl <= 1'b0;
                        //i2c_data_r1 <= data_r1;
                        cnt <= 0;
                    end
                    default  :  ;
                endcase
            end	
            st_stop: begin                           //结束I2C操作
                case(cnt)
                    6'd0: begin
                        sda_oe <= 1'b1;             //结束I2C
                        sda_out <= 1'b0;
                    end
                    6'd1: scl     <= 1'b1;
                    6'd3: begin
                        sda_out <= 1'b1;
                    end
                    6'd15: i2c_done <= 1'b1; //向上层模块传递I2C结束信号
                    6'd16: begin
                        st_done <= 1'b1;
                        cnt <= 0;
                    end
                    default  : ;
                endcase
            end
        endcase
        
    end
end

reg data_lock;
// 数据锁存：读完就保持，新触发再更新
always @(posedge dri_clk or negedge rst_n) begin
    if(!rst_n) begin
        data_lock <= 1'b0;
    end
    else if(i2c_start) begin
        // 新I2C传输开始，解锁，允许接收新数据
        data_lock <= 1'b0;
    end
    else if(cur_state == st_stop && st_done) begin
        // 一次I2C传输全部结束，锁定当前数据
        data_lock <= 1'b1;
    end
end

// 最终输出：仅解锁时更新，锁定后永久保持
always @(posedge dri_clk or negedge rst_n) begin
    if(!rst_n) begin
        i2c_data_r0 <= 16'd0;
        i2c_data_r1 <= 16'd0;
    end
    else if(!data_lock) begin
        i2c_data_r0 <= data_r0;
        i2c_data_r1 <= data_r1;
    end
    // data_lock=1 时，自动保持，不赋值
end

endmodule
