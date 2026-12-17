#!/usr/bin/env bash
# checked-upload.sh — загрузка с проверкой контрольной суммы на приёме
SUM="6877d3673a4994b2255e7e0f0cd43a929c690c58bfd2d4cafecd184d47f08d58"

curl -u admin \
  -H "X-Checksum-Sha256:$SUM" \
  -T myapp-1.0.1.tar.gz \
  -w "\nHTTP-код: %{http_code}\n" \
  http://localhost:8081/artifactory/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz
