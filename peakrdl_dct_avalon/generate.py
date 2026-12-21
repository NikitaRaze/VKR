# Adapted from RDL_quick_start_guide/generate.py for the DCT Avalon-MM slave.
import sys
from pathlib import Path
from systemrdl import RDLCompiler, RDLCompileError
from peakrdl_regblock import RegblockExporter
from peakrdl_regblock.cpuif.avalon import Avalon_Cpuif_flattened
from peakrdl_html import HTMLExporter
from peakrdl_regblock.udps import ALL_UDPS

base = Path(__file__).resolve().parent
output = base / "generated"
input_files = [
    str(base / "dct_regs.rdl")
]

# Create an instance of the compiler
rdlc = RDLCompiler()

# Register all UDPs that 'regblock' requires
for udp in ALL_UDPS:
    rdlc.register_udp(udp)

try:
    # Compile your RDL files
    for input_file in input_files:
        rdlc.compile_file(input_file)

    # Elaborate the design
    root = rdlc.elaborate()
except RDLCompileError:
    # A compilation error occurred. Exit with error code
    sys.exit(1)

# Export a SystemVerilog implementation
exporter = RegblockExporter()
exporter.export(
    root, str(output),
    cpuif_cls=Avalon_Cpuif_flattened,
    address_width=18,  # 16 Avalon word address bits + 2 byte offset bits
    default_reset_activelow=True,
    default_reset_async=True,
    err_if_bad_addr=True,
    err_if_bad_rw=True,
    generate_hwif_report=True,
    retime_read_fanin=False,  # Nios bridge samples read data in the request cycle
    # retime_read_response=True,
    # retime_external_reg=True,
    # retime_external_regfile=True,
    # retime_external_mem=True,
    # retime_external_addrmap=True,
)

# Keep the two MEM_CMD blocks named for Quartus II 11.0 SP1 RTL Viewer.
rtl_path = output / "dct_regs.sv"
rtl = rtl_path.read_text(encoding="utf-8")
for field in ("write_input", "read_output"):
    marker = f"// Field: dct_regs.MEM_CMD.{field}\n    always_comb begin"
    if rtl.count(marker) != 1:
        raise RuntimeError(f"Unexpected PeakRDL layout for MEM_CMD.{field}")
    rtl = rtl.replace(marker, marker + " : cmd_" + field)
rtl_path.write_text(rtl, encoding="utf-8")

HTMLExporter(reverse_fields=True).export(root.top, str(base / "html"))
