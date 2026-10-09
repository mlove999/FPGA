# 命名约定
- 自编模块、文件、端口和信号用snake_case；模块名与主文件名一致。
- 参数/常量用UPPER_SNAKE_CASE。参考IP原有命名不批量改写。
- 时钟名注明域和用途，如clk_pix、clk_mem、clk_audio；复位低有效后缀_n。
- 握手使用valid/ready；FIFO状态使用full/empty；方向或宽度不清时在接口说明中补齐。
- 每条跨域信号标明源域、目标域、同步方式；不用名称代替实际CDC验证。
- 约束层次引用随RTL修改同步核查，禁止仅改名后保留失配约束。
