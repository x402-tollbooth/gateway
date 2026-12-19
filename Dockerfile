# syntax=docker/dockerfile:1

# Stage 1: install dependencies and build.
# The build output is plain JavaScript and declarations, independent of the
# target CPU architecture, so this stage always runs on the build host's native
# platform. This avoids running tsc/esbuild under QEMU when building arm64.
FROM --platform=$BUILDPLATFORM node:20-alpine@sha256:fb4cd12c85ee03686f6af5362a0b0d56d50c58a04632e6c0fb8363f609372293 AS builder

WORKDIR /app

COPY package.json package-lock.json* ./
RUN npm ci

COPY src/ src/
COPY scripts/ scripts/
COPY tsconfig.json vitest.config.ts ./

RUN npm run build

# Stage 2: production image, built for each target platform so any dependency
# with a native component resolves to the right binary.
FROM node:20-alpine@sha256:fb4cd12c85ee03686f6af5362a0b0d56d50c58a04632e6c0fb8363f609372293

WORKDIR /app

COPY package.json package-lock.json* ./
RUN npm ci --omit=dev && \
    rm -rf /tmp/* /root/.npm/_cacache

COPY --from=builder /app/dist ./dist

EXPOSE 3000

ENTRYPOINT ["node", "dist/cli.js"]
CMD ["start"]
