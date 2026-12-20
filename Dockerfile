FROM node:24-alpine AS frontend-build
WORKDIR /workspace
COPY package*.json ./
RUN npm ci
COPY angular.json tsconfig*.json index.html styles.css ./
COPY public ./public
COPY src ./src
RUN npm run build

FROM node:24-alpine AS production
WORKDIR /app
ENV NODE_ENV=production
COPY api/package*.json ./
RUN npm ci --omit=dev && npm cache clean --force
COPY api/server.js api/migrate.js ./
COPY api/migrations ./migrations
COPY --from=frontend-build /workspace/dist/maxup/browser ./public
USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s CMD node -e "fetch('http://127.0.0.1:3000/api/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"
CMD ["npm", "start"]
