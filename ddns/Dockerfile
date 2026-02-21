FROM alpine:3.18
RUN apk add --no-cache bash curl jq
WORKDIR /app
COPY update.sh /app/update.sh
RUN chmod +x /app/update.sh
VOLUME ["/data"]
ENTRYPOINT ["/app/update.sh"]
