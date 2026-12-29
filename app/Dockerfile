# Stage 1: install dependencies into a virtual environment
FROM python:3.13-slim AS build
WORKDIR /app
RUN python -m venv --without-pip /venv
COPY requirements.txt .
RUN pip --python /venv/bin/python install --no-cache-dir -r requirements.txt

# Stage 2: copy only what the service needs to run
FROM python:3.13-slim
ENV PATH=/venv/bin:$PATH \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1
WORKDIR /app
# pip is not needed at run time, and scanners report the packages bundled in it
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin pulsecheck \
  && pip uninstall --yes --root-user-action=ignore pip \
  && rm -r /usr/local/lib/python3.13/ensurepip
COPY --from=build /venv /venv
COPY pulsecheck ./pulsecheck
COPY targets.yaml .
# A numeric user lets Kubernetes verify runAsNonRoot
USER 10001
EXPOSE 8000
HEALTHCHECK --interval=15s --timeout=3s --start-period=10s \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/healthz', timeout=2)"]
CMD ["uvicorn", "--factory", "pulsecheck.main:create_app", "--host", "0.0.0.0", "--port", "8000"]
