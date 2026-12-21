FROM python:3.12-slim
WORKDIR /kingdom
COPY kingdom ./kingdom
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
ENV KINGDOM_OFFLINE=1
ENV KINGDOM_HOME=/kingdom/data
ENV KINGDOM_SEAL=kingdom-dev-seal
CMD ["python", "-m", "kingdom", "boot"]
