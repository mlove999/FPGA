# SPI mode 3 has >=2 control periods (80ns) between card launch and sampling.
# SDSDv17.pdf p37 specifies up to 50ns identification output delay. Reserve
# another 10ns for clock output + board roundtrip; the current card is unqualified.
# This conservative envelope is also exercised by tb_spi (60ns response).
# The final exception report did not enumerate this constraint after the
# MISO sample register was packed into its input PAD. Do not claim it matched.
# Retain the explicit interface budget as an outstanding physical IO check.
puts "M0_SPI_IO_BUDGET_20NS_NOT_STA_VERIFIED"
