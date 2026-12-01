FROM node:24-bookworm-slim
WORKDIR /app
RUN npm install -g pnpm@11.25.0
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
COPY packages ./packages
COPY services/dispatcher ./services/dispatcher
RUN pnpm install --frozen-lockfile --filter @daqqa/dispatcher...
EXPOSE 8080
CMD ["pnpm", "--filter", "@daqqa/dispatcher", "start"]
