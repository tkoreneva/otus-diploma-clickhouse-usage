FROM apache/superset:latest

USER root

RUN curl https://bootstrap.pypa.io/get-pip.py -o get-pip.py && \
    /app/.venv/bin/python get-pip.py && \
    rm get-pip.py
RUN /app/.venv/bin/pip install --no-cache-dir clickhouse-connect

USER superset
