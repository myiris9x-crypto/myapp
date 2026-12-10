set -e
flutter create --platforms=web .
flutter pub get
flutter build web --release --no-web-resources-cdn --base-href /myapp/
cp pwa/sw.js build/web/sw.js
cd build/web
FILES=$(find . -type f ! -name sw.js ! -name '*.map' ! -name '.*' | sed 's/.*/"&"/' | paste -sd, -)
sed -i "s#__FILES__#\"./\",$FILES#" sw.js
sed -i "s#__VERSION__#$GITHUB_RUN_NUMBER#" sw.js
sed -i 's#</body>#<script>if("serviceWorker" in navigator){navigator.serviceWorker.register("sw.js");}</script></body>#' index.html