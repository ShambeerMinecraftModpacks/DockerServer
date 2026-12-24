cd ..
New-Item -ItemType Directory -Force -Path ./dist | Out-Null
docker save -o ./dist/mcpack.tar mcpack:1.0