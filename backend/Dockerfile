FROM node:22-slim
WORKDIR /app
COPY package.json ./
COPY src ./src
ENV NODE_ENV=production PORT=8080 DB_PATH=/data/tripinstays.db
VOLUME /data
EXPOSE 8080
CMD ["sh", "-c", "node src/seed.js && node src/server.js"]
