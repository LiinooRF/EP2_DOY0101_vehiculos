# ---------- Etapa 1: build ----------
FROM eclipse-temurin:25-jdk-alpine AS build
WORKDIR /workspace

# Se copia primero lo que cambia poco para aprovechar la cache de capas
COPY .mvn/ .mvn/
COPY mvnw pom.xml ./
RUN chmod +x mvnw && ./mvnw -B -q dependency:go-offline

COPY src/ src/
RUN ./mvnw -B -q package -DskipTests

# ---------- Etapa de pruebas (solo la usa el pipeline) ----------
# Corre los tests y la puerta de cobertura de JaCoCo dentro del contenedor, con el
# mismo JDK que construye la app. Si un test falla, el build de esta etapa falla.
# Uso: docker buildx build --target reporte-tests --output type=local,dest=reporte .
# Un "docker build ." normal no pasa por aqui: la imagen final no depende de esta etapa.
FROM build AS test
RUN ./mvnw -B verify

# Exporta los reportes para subirlos como artefacto del pipeline
FROM scratch AS reporte-tests
COPY --from=test /workspace/target/site/jacoco/ /jacoco/
COPY --from=test /workspace/target/surefire-reports/ /surefire/

# ---------- Etapa final: runtime ----------
FROM eclipse-temurin:25-jre-alpine AS runtime
WORKDIR /app

# Actualiza los paquetes del sistema para incorporar parches de seguridad (p. ej. brotli-libs)
RUN apk upgrade --no-cache && addgroup -S app && adduser -S app -G app

COPY --from=build /workspace/target/ms-vehiculos.jar app.jar

# Trazabilidad: el commit queda dentro de la imagen y visible en /actuator/info
ARG GIT_SHA=unknown
ENV GIT_SHA=${GIT_SHA}
LABEL org.opencontainers.image.revision=${GIT_SHA} \
      org.opencontainers.image.title="ms-vehiculos"

ENV JAVA_OPTS="-XX:MaxRAMPercentage=75 -XX:+UseContainerSupport"
EXPOSE 9004
USER app

HEALTHCHECK --interval=30s --timeout=3s --start-period=40s --retries=3 \
  CMD wget -qO- http://localhost:9004/actuator/health || exit 1

ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar app.jar"]
