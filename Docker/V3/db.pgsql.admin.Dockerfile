# SPDX-License-Identifier: Apache-2.0
# Licensed to the Ed-Fi Alliance under one or more agreements.
# The Ed-Fi Alliance licenses this file to you under the Apache License, Version 2.0.
# See the LICENSE and NOTICES files in the project root for more information.

FROM edfialliance/ods-api-db-admin:7.1642-5.0.0@sha256:36f13b20724e61616fbb95876f0bfa329b9757a9b31f195c3c05728f12b38887 AS legacy_assets

FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf AS prep

COPY --from=legacy_assets /docker-entrypoint-initdb.d/1-init-database.sh /tmp/1-init-database.sh
COPY --from=legacy_assets /tmp/EdFi_Admin.sql /tmp/EdFi_Admin.sql
COPY --from=legacy_assets /tmp/EdFi_Security.sql /tmp/EdFi_Security.sql
# hadolint ignore=DL3022
COPY --from=assets Docker/Settings/shared/DB-Admin/pgsql/entrypoint.sh /tmp/entrypoint.sh
# hadolint ignore=DL3022
COPY --from=assets Docker/Settings/shared/DB-Admin/pgsql/run-adminapi-migrations.sh /tmp/3-run-adminapi-migrations.sh
# hadolint ignore=DL3022
COPY --from=assets Application/EdFi.Ods.AdminApi.V3/Artifacts/PgSql/Structure/Admin/ /tmp/AdminApiScripts/Admin/PgSql
# hadolint ignore=DL3022
COPY --from=assets Application/EdFi.Ods.AdminApi.V3/Artifacts/PgSql/Structure/Security/ /tmp/AdminApiScripts/Security/PgSql
# hadolint ignore=DL3022
COPY --from=assets Docker/Settings/dev/adminapi-test-seeddata.sql /tmp/AdminApiScripts/Admin/PgSql/adminapi-test-seeddata.sql

RUN sed -i 's/\r$//' /tmp/entrypoint.sh && \
    chmod 755 /tmp/entrypoint.sh && \
    sed -i 's/\r$//' /tmp/1-init-database.sh && \
    sed -i 's/\r$//' /tmp/3-run-adminapi-migrations.sh && \
    sed -i 's/\r$//' /tmp/AdminApiScripts/Admin/PgSql/* && \
    chmod -R 777 /tmp/AdminApiScripts/Admin/PgSql/* && \
    sed -i 's/\r$//' /tmp/AdminApiScripts/Security/PgSql/* && \
    chmod -R 777 /tmp/AdminApiScripts/Security/PgSql/*

FROM dhi.io/postgres:16.16-debian13@sha256:ba6a8e52a1f215d810faa229242bf6dca1f15b7d2bfb9faae49fd91b02f34e48 AS base
USER root

FROM base AS setup
LABEL maintainer="Ed-Fi Alliance, LLC and Contributors <techsupport@ed-fi.org>"

# hadolint ignore=DL3002
USER root

COPY --from=prep /tmp/entrypoint.sh /usr/local/bin/adminapi-db-entrypoint.sh
COPY --from=prep /tmp/1-init-database.sh /docker-entrypoint-initdb.d/1-init-database.sh
COPY --from=prep /tmp/3-run-adminapi-migrations.sh /docker-entrypoint-initdb.d/3-run-adminapi-migrations.sh
COPY --from=prep /tmp/EdFi_Admin.sql /tmp/EdFi_Admin.sql
COPY --from=prep /tmp/EdFi_Security.sql /tmp/EdFi_Security.sql
COPY --from=prep /tmp/AdminApiScripts /tmp/AdminApiScripts

USER postgres

EXPOSE 5432

ENTRYPOINT ["/usr/local/bin/adminapi-db-entrypoint.sh"]


