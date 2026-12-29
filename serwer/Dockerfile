# Plik: Dockerfile
FROM dart:stable AS build
WORKDIR /src
COPY . .
# Obraz dart nie ma Fluttera, a workspace od modułu 9.2 zawiera aplikację
# Flutter: na czas budowania serwera usuwamy ją z listy członków.
RUN sed -i '/packages\/taskboard_app/d' pubspec.yaml && dart pub get
RUN cd packages/taskboard_server && \
    dart build cli --target bin/server.dart -o /out

FROM scratch
# /runtime/ z obrazu dart zawiera minimalne biblioteki systemowe (libc,
# certyfikaty CA) potrzebne programowi skompilowanemu AOT.
COPY --from=build /runtime/ /
COPY --from=build /out/bundle /app
ENV HOST=0.0.0.0 PORT=8080 LOG_FORMAT=json DATA_DIR=/data
VOLUME /data
EXPOSE 8080
ENTRYPOINT ["/app/bin/server"]
