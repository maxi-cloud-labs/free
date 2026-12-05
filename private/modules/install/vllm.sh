#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The CPU build for aarch64 (the PyPI wheel is the CUDA build)
V=$(echo ${VERSION#v} | sed 's/rc[0-9]*$//')
FILE=vllm-${V}+cpu-cp38-abi3-manylinux_2_39_aarch64.whl
cd /home/ai/build
WGET https://github.com/vllm-project/vllm/releases/download/${VERSION}/vllm-${V}%2Bcpu-cp38-abi3-manylinux_2_39_aarch64.whl $FILE
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -s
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
