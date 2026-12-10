# Multi-stage build: SDK solo en la etapa de compilación; runtime ligero en la final.
# Etapa 1: compilación/publicación con .NET SDK 10 sobre Debian 13
FROM debian:13 AS build

WORKDIR /src

RUN DEBIAN_FRONTEND=noninteractive apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    libicu-dev \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

RUN curl -sSL https://dot.net/v1/dotnet-install.sh | bash /dev/stdin --channel 10.0 --install-dir /usr/share/dotnet \
    && ln -s /usr/share/dotnet/dotnet /usr/bin/dotnet

ENV DOTNET_ROOT=/usr/share/dotnet \
    PATH=$PATH:/usr/share/dotnet

COPY TecNM.Api.csproj ./
RUN dotnet restore TecNM.Api.csproj

COPY . ./
RUN dotnet publish TecNM.Api.csproj -c Release -o /app/out

# Etapa 2: runtime ASP.NET Core 10 (sin SDK) + cliente PostgreSQL 19 para respaldos
FROM debian:13

WORKDIR /app

RUN DEBIAN_FRONTEND=noninteractive apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    libicu-dev \
    libssl-dev \
    tzdata \
    postgresql-common \
    && /usr/share/postgresql-common/pgdg/apt.postgresql.org.sh -y \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends postgresql-client-19 \
    && rm -rf /var/lib/apt/lists/*

RUN curl -sSL https://dot.net/v1/dotnet-install.sh | bash /dev/stdin --channel 10.0 --runtime aspnetcore --install-dir /usr/share/dotnet \
    && ln -s /usr/share/dotnet/dotnet /usr/bin/dotnet

ENV DOTNET_ROOT=/usr/share/dotnet \
    PATH=$PATH:/usr/share/dotnet \
    DOTNET_RUNNING_IN_CONTAINER=true \
    ASPNETCORE_URLS=http://+:6060

COPY --from=build /app/out ./out

WORKDIR /app/out

EXPOSE 6060

ENTRYPOINT ["dotnet", "TecNM.Api.dll"]
