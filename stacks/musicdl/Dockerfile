# python + ffmpeg + deno (yt-dlp needs a javascript runtime for youtube); python packages in requirements.txt
FROM denoland/deno:bin-2.9.9 AS deno

FROM python:3.13.13-slim-trixie
COPY --from=deno /deno /usr/local/bin/deno
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg && rm -rf /var/lib/apt/lists/*
COPY requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r /app/requirements.txt
COPY musicdl.py /app/musicdl.py
ENTRYPOINT ["python", "-u", "/app/musicdl.py"]
