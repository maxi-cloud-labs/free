#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Markdown files served by docsify (lib of the docsify module)
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git /home/ai/build/cache/clone/agencyagents/ $DIR/
cd $DIR
# docsify 5 builds into dist (lib before)
ln -sf /usr/local/modules/docsify/dist/docsify.min.js
ln -sf /usr/local/modules/docsify/dist/plugins
ln -sf /usr/local/modules/docsify/dist/themes

cat > index.html <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, minimum-scale=1.0, shrink-to-fit=no, viewport-fit=cover">
<title>Agency Agents</title>
<meta name="description" content="Agency Agents">
<link rel="stylesheet" href="themes/core.min.css">
<link rel="stylesheet" href="themes/addons/vue.min.css">
</head>
<body>
<div id="app"></div>
<script>
window.\$docsify = {
	name: 'Agency Agents',
	homepage: 'README.md'
};
</script>
<script src="docsify.min.js"></script>
<script src="plugins/search.min.js"></script>
</body>
</html>
EOF
