# Container for running the NISAR Cookbook notebooks.
# Builds the `isce3` Pixi environment defined in pixi.toml on top of the
# OpenSARlab base image (which provides JupyterLab and Pixi).
#
# Build (from the repository root):
#   docker build -t nisar-cookbook .
#
# Run (mount the repository so notebooks and outputs persist locally):
#   docker run --name nisar-cookbook -p 127.0.0.1:8888:8888 \
#       -v "<path-to-repo>:/workspace" nisar-cookbook
# On Linux, add --user "$(id -u):$(id -g)" to `docker run` so files written to the mounted
# repository are owned by you. On Windows/macOS (Docker Desktop) this isn't needed.
# Then open the http://127.0.0.1:8888/... link (including its token) printed in the terminal.

FROM ghcr.io/asfopensarlab/deployment-opensarlab-container_sar:v1.3.2

USER root

# Serve JupyterLab from /workspace, where the repository is mounted at run time.
WORKDIR /workspace
RUN mkdir -p /usr/local/etc/jupyter/jupyter_server_config.d \
    && echo '{"ServerApp": {"root_dir": "/workspace"}}' \
       > /usr/local/etc/jupyter/jupyter_server_config.d/workspace.json

# Use a cache directory any user can write to, so the image works for whichever
# user runs it (avoids matplotlib permission warnings under a different uid).
ENV MPLCONFIGDIR=/tmp/matplotlib

ARG PIXI_MANIFEST_PATH=/tmp/pixi.toml
ARG PIXI_ENV=isce3

## Build Pixi environment
COPY pixi.toml pixi.lock* /tmp/

RUN pixi install --locked --manifest-path ${PIXI_MANIFEST_PATH} -e ${PIXI_ENV}

## Register Pixi environment with ipykernel
RUN pixi run --manifest-path ${PIXI_MANIFEST_PATH} -e ${PIXI_ENV} \
    python -m ipykernel install \
    --prefix=/usr/local \
    --name ${PIXI_ENV} \
    --display-name "${PIXI_ENV} (Python)"

## Make shell commands (`!`) in notebooks run inside the Pixi environment
COPY setup_notebook_shell.py /tmp/setup_notebook_shell.py

RUN python /tmp/setup_notebook_shell.py \
    --manifest-path ${PIXI_MANIFEST_PATH} \
    --env-name ${PIXI_ENV}

## Let any user (the person running the container) use the environment.
## No `USER` is set at the end, so the container runs as whoever `docker run --user` specifies.
RUN chmod -R a+rwX /tmp/.pixi /tmp/pixi.toml /tmp/pixi.lock
