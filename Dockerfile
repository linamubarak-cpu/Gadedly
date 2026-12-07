# Gadedly website container. Works on Back4app Containers, Koyeb, SnapDeploy, Railway, Fly.io, or any Docker host.
# Build from the repository root:  docker build -t gadedly .   →   docker run -p 8080:8080 gadedly
FROM node:22-alpine
WORKDIR /app
ENV NODE_ENV=production \
    PORT=8080
# The website has no npm dependencies, so we only copy its files
COPY web/ ./
# Never ship a local database or uploads: the server seeds a fresh demo database on start
RUN rm -f data/db.json && mkdir -p data/uploads && chown -R node:node /app
USER node
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s CMD wget -qO- http://127.0.0.1:${PORT}/api/health || exit 1
CMD ["node", "server.js"]
