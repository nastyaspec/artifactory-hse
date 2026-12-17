#!/usr/bin/env bash
# upload.sh — публикация готового архива в Artifactory
VERSION="1.0.0"

curl -u admin -T myapp-$VERSION.tar.gz \
  http://localhost:8081/artifactory/myapp-local/myapp/$VERSION/myapp-$VERSION.tar.gz
