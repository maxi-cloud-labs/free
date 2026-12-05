#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=comfyui-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/Comfy-Org/ComfyUI/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR/venv -s
# CPU only: the aarch64 wheels of PyPI now pull CUDA, so use the PyTorch CPU index
$DIR/venv/bin/pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cpu
$DIR/venv/bin/pip install -r $DIR/requirements.txt
