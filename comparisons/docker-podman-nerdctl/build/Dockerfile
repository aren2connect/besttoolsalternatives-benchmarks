FROM docker.io/library/golang:1.25-alpine AS build
WORKDIR /src
COPY main.go .
RUN CGO_ENABLED=0 go build -o /app main.go
FROM docker.io/library/alpine:3.22
COPY --from=build /app /app
CMD ["/app"]
