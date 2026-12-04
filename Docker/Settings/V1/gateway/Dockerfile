# SPDX-License-Identifier: Apache-2.0
# Licensed to the Ed-Fi Alliance under one or more agreements.
# The Ed-Fi Alliance licenses this file to you under the Apache License, Version 2.0.
# See the LICENSE and NOTICES files in the project root for more information.

# Tag nginx:1.31.9-alpine3.24-slim
FROM nginx:1.31.10-alpine3.24-slim@sha256:c293b28729906d97fa5302fce3bd79bd27a3ea9a5d9604e21c6ff0ebf14549fc
LABEL maintainer="Ed-Fi Alliance, LLC and Contributors <techsupport@ed-fi.org>"

RUN apk upgrade --no-cache

ARG ADMIN_API_VIRTUAL_NAME=adminapi
ARG ODS_VIRTUAL_NAME=api

ENV ADMIN_API_VIRTUAL_NAME=${ADMIN_API_VIRTUAL_NAME}
ENV ODS_VIRTUAL_NAME=${ODS_VIRTUAL_NAME}

COPY ./default.conf.template /etc/nginx/templates/

EXPOSE 443
