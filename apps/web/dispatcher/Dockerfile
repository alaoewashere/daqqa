FROM node:24-bookworm-slim
WORKDIR /app
COPY worker.mjs ./worker.mjs
USER node
EXPOSE 8080
CMD ["node", "worker.mjs"]
