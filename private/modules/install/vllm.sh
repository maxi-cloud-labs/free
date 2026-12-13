#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The CPU build for aarch64 (the PyPI wheel is the CUDA build)
V=$(echo ${VERSION#v} | sed 's/rc[0-9]*$//')
FILE=vllm-${V}+cpu-cp38-abi3-manylinux_2_39_aarch64.whl
cd /home/ai/build
WGET https://github.com/vllm-project/vllm/releases/download/${VERSION}/vllm-${V}%2Bcpu-cp38-abi3-manylinux_2_39_aarch64.whl $FILE
cd /home/ai
"$PIPSH" -f $DIR -s
# torch, torchvision, torchaudio from the CPU index only, as pinned by the wheel: the aarch64 wheels of PyPI pull CUDA
TORCH=$($DIR/bin/python -I -c '
import sys, zipfile
from pip._vendor.packaging.requirements import Requirement
z = zipfile.ZipFile(sys.argv[1])
m = [n for n in z.namelist() if n.endswith(".dist-info/METADATA")][0]
for l in z.read(m).decode().splitlines():
	if l.startswith("Requires-Dist: "):
		r = Requirement(l[15:])
		if r.name in ("torch", "torchvision", "torchaudio") and (not r.marker or r.marker.evaluate({"extra": ""})):
			print(r.name + str(r.specifier))
' "/home/ai/build/$FILE")
echo "CPU index: $TORCH"
$DIR/bin/pip install $TORCH --index-url https://download.pytorch.org/whl/cpu
$DIR/bin/pip install /home/ai/build/$FILE --extra-index-url https://download.pytorch.org/whl/cpu
# The Pi 5 boots with numa=fake=8 and numa_policy=interleave: 8 nodes of 1 GiB sharing the 4 cores. vLLM checks the KV cache
# against the free memory of the node of its first core (always short); the memory is the whole RAM, interleaved: its
# non-NUMA path (system-wide numbers) is used
F=$(echo $DIR/lib/python3*/site-packages/vllm/utils/cpu_resource_utils.py)
sed -i 's|meminfo_path = f"/sys/devices/system/node/node{node_id}/meminfo"|meminfo_path = "/nonexistent"  # maxi: fake NUMA of the Pi 5|' "$F"
grep -q 'maxi: fake NUMA' "$F" || exit 1
