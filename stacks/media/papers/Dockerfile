# the swarm helper of many copies (mit), exactly the release that was read before it went in here.
# python stays below 3.14: libtorrent has no newer wheels.
FROM python:3.13.15-slim-trixie
ADD --checksum=sha256:5076cb7a68a4bbdef73207242b32d63eb29c8127acfc1302d6f20426f1be95e5 \
    https://swarm.manyarchives.org/release/swarm/swarm.zip /tmp/swarm.zip
COPY requirements.txt bundles.txt start.py /app/
# only the two files the download needs. the helper expects its share next to itself; start.py puts
# the share into the data folder, the one place that can be written.
RUN pip install --no-cache-dir -r /app/requirements.txt \
 && python -c "import zipfile; z = zipfile.ZipFile('/tmp/swarm.zip'); [z.extract(n, '/app') for n in ('volunteer.py', 'paper_seed.py', 'LICENSE')]" \
 && rm /tmp/swarm.zip \
 && mkdir /app/data \
 && ln -s data/share/share.json /app/share.json \
 && ln -s data/share/metadata /app/metadata
ENTRYPOINT ["python", "-u", "/app/start.py"]
