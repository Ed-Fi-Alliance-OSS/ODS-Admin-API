# SPDX-License-Identifier: Apache-2.0
# Licensed to the Ed-Fi Alliance under one or more agreements.
# The Ed-Fi Alliance licenses this file to you under the Apache License, Version 2.0.
# See the LICENSE and NOTICES files in the project root for more information.

FROM postgres:16.16-alpine3.24@sha256:42914b05f8e415ea80eb523e0e969468b03c9275dbe9de3fe7d465d2b0f3b7c9

LABEL maintainer="Ed-Fi Alliance, LLC and Contributors <techsupport@ed-fi.org>"

WORKDIR /app

COPY --chmod=500 ./init.sh .

# Normalize line endings in case the file was edited on Windows
RUN sed -i 's/\r$//' ./init.sh

EXPOSE 5432
ENTRYPOINT ["/app/init.sh"]