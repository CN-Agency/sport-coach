FROM node:26-alpine AS builder
WORKDIR /app

COPY package.json ./
RUN npm i

COPY . .
RUN npm run build

# Not `FROM builder`: that would ship the build's node_modules, including TypeScript 7's
# native Go binary, which image scanners flag for every Go stdlib CVE.
FROM node:26-alpine AS runner

# serve@14.2.x pins compression to exactly 1.8.1 (CVE-2026-87776, fixed in 1.8.2) and npm
# overrides are ignored by `npm install -g`, hence a local install. Drop the override once
# serve ships with compression >= 1.8.2.
# The wrapper package.json must not be named "serve": image scanners read it as an ancient
# serve@1.0.0 and report every serve CVE prior to 10.1.2.
WORKDIR /opt/serve
RUN printf '%s' '{"name":"pixel-art-draw-runtime","private":true,"overrides":{"compression":"1.8.2"}}' > package.json \
	&& npm install --omit=dev --no-fund --no-audit serve@14.2.6 \
	&& npm cache clean --force
ENV PATH=/opt/serve/node_modules/.bin:$PATH

WORKDIR /app
RUN rm -rf /usr/local/lib/node_modules /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /usr/local/bin/yarn /usr/local/bin/yarnpkg /opt/yarn-*

ENV NO_UPDATE_CHECK=1

COPY serve.json ./
COPY --from=builder /app/dist ./dist

USER node

EXPOSE 8000

CMD ["serve", "dist", "--config", "/app/serve.json", "--listen", "8000", "--no-clipboard", "--no-request-logging"]