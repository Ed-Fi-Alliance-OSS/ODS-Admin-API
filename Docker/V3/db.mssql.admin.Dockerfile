# SPDX-License-Identifier: Apache-2.0
# Licensed to the Ed-Fi Alliance under one or more agreements.
# The Ed-Fi Alliance licenses this file to you under the Apache License, Version 2.0.
# See the LICENSE and NOTICES files in the project root for more information.

FROM mcr.microsoft.com/mssql/server:2022-CU27-GDR2-ubuntu-22.04@sha256:11927f5edc5122658e90b3a80ee36e8aef779310bf771415c1d89271859c73fd AS base
USER root
RUN apt-get update && apt-get install unzip -y dos2unix busybox openssl libxml2
LABEL maintainer="Ed-Fi Alliance, LLC and Contributors <techsupport@ed-fi.org>"

ENV MSSQL_USER=${SQLSERVER_USER}
ENV MSSQL_PASSWORD=${SQLSERVER_PASSWORD}
ENV MSSQL_DB=master

ARG STANDARD_VERSION="5.0.0"
ARG ADMIN_VERSION="7.2.49"
ARG SECURITY_VERSION="7.2.48"

USER root

RUN useradd -M -s /bin/bash -u 10099 -g 0 edfi  && \
    mkdir -p -m 770 /var/opt/edfi && chgrp -R 0 /var/opt/edfi /var/opt/mssql && \
    wget -nv -O /tmp/sqlpackage.zip "https://aka.ms/sqlpackage-linux" && \
    unzip -o /tmp/sqlpackage.zip -d /opt/sqlpackage && \
    chmod +x /opt/sqlpackage/sqlpackage
FROM base AS setup

USER root

COPY Settings/shared/DB-Admin/mssql/healthcheck.sh /usr/local/bin/healthcheck.sh
RUN chmod +x /usr/local/bin/healthcheck.sh

COPY Settings/shared/DB-Admin/mssql/init-database.sh /tmp/init/3-init-database.sh
COPY Settings/shared/DB-Admin/mssql/entrypoint.sh /tmp/init/entrypoint.sh

COPY Settings/shared/DB-Admin/mssql/run-adminapi-migrations.sh /docker-entrypoint-initdb.d/3-run-adminapi-migrations.sh
COPY --from=assets Application/EdFi.Ods.AdminApi.V3/Artifacts/MsSql/Structure/Admin/ /tmp/AdminApiScripts/Admin/MsSql
COPY --from=assets Application/EdFi.Ods.AdminApi.V3/Artifacts/MsSql/Structure/Security/ /tmp/AdminApiScripts/Security/MsSql
COPY Settings/dev/adminapi-test-seeddata.sql /tmp/AdminApiScripts/Admin/MsSql/adminapi-test-seeddata.sql

RUN wget -q -O /tmp/EdFi_Admin.zip "https://pkgs.dev.azure.com/ed-fi-alliance/Ed-Fi-Alliance-OSS/_apis/packaging/feeds/EdFi/nuget/packages/EdFi.Database.Admin.BACPAC.Standard.${STANDARD_VERSION}/versions/${ADMIN_VERSION}/content" && \
    wget -q -O /tmp/EdFi_Security.zip "https://pkgs.dev.azure.com/ed-fi-alliance/Ed-Fi-Alliance-OSS/_apis/packaging/feeds/EdFi/nuget/packages/EdFi.Database.Security.BACPAC.Standard.${STANDARD_VERSION}/versions/${SECURITY_VERSION}/content" && \
    unzip -p /tmp/EdFi_Admin.zip EdFi_Admin.bacpac > /tmp/EdFi_Admin.bacpac && \
    unzip -p /tmp/EdFi_Security.zip EdFi_Security.bacpac > /tmp/EdFi_Security.bacpac && \
    dos2unix /tmp/EdFi_Admin.bacpac && \
    dos2unix /tmp/EdFi_Security.bacpac && \
    dos2unix /tmp/init/3-init-database.sh && \
    chmod +x /tmp/init/3-init-database.sh && \
    rm -f /tmp/EdFi_Admin.zip  && \
    rm -f /tmp/EdFi_Security.zip && \
    dos2unix /docker-entrypoint-initdb.d/3-run-adminapi-migrations.sh && \
    # Admin
    dos2unix /tmp/AdminApiScripts/Admin/MsSql/* && \
    chmod -R 777 /tmp/AdminApiScripts/Admin/MsSql/* && \
    # Security
    dos2unix /tmp/AdminApiScripts/Security/MsSql/* && \
    chmod -R 777 /tmp/AdminApiScripts/Security/MsSql/*

EXPOSE 1433

USER edfi

ENTRYPOINT ["/bin/bash", "/tmp/init/entrypoint.sh"]


