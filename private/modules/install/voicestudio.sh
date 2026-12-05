#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As deploy/Dockerfile: the frontend built by bun, the python package of pyproject.toml (omnivoice, torch trio pinned by
# deploy/torch-constraints.txt: CPU wheels on arm64) installed by uv in the venv $DIR, backend/ omnivoice/ alembic.ini and
# frontend/dist in $DIR/app. Run: cd $DIR/app && PYTHONPATH=$DIR/app/backend OMNIVOICE_SERVER_MODE=1 $DIR/bin/python -m uvicorn
# backend.main:app --port 3900, with OMNIVOICE_DATA_DIR and HF_HOME in /disk/admin/modules/voicestudio
# libopus-dev: sphn (demucs) links the system opus instead of building its copy with cmake (fails)
apt-get -y install ffmpeg libsndfile1 libopus-dev
FILE=voicestudio-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/debpalash/VoiceStudio/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
bun install --frozen-lockfile || exit 1
bun run --cwd frontend build || exit 1
rm -rf $DIR
python3 -m venv $DIR
$DIR/bin/pip install uv
# Bytecode compiled now: /usr/local/modules is read-only at runtime
$DIR/bin/uv pip install --python $DIR/bin/python --compile-bytecode --constraint deploy/torch-constraints.txt . || exit 1
mkdir -p $DIR/app/frontend
cp -a backend omnivoice alembic.ini $DIR/app/
cp -a frontend/dist $DIR/app/frontend/
$DIR/bin/python -m compileall -q $DIR/app
cd /home/ai/build
rm -rf /home/ai/build/$MODULE
$DIR/bin/python -c "import torch, torchaudio, torchvision; print(torch.__version__)" || exit 1
[ -f $DIR/app/frontend/dist/index.html ] || exit 1
