./create_offline_jar.bat
cd ../src
docker build -t mcpack:1.0 .
cd ..
New-Item -ItemType Directory -Force -Path ./dist | Out-Null
docker save -o ./dist/mcpack.tar mcpack:1.0
