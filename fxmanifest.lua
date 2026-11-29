fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'Astoria-Blips'
author 'Masiro'
version '2.0.2'
description 'Shop status blips and in-world shop management UI for Astoria'

ui_page 'web/index.html'

shared_scripts {
    '@qb-core/shared/locale.lua',
    'config.lua',
    'locales/*.lua',
    'bridge.lua'
}

client_scripts {
    'client.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server.lua'
}

files {
    'web/index.html',
    'web/style.css',
    'web/app.js'
}

dependencies {
    'oxmysql'
}
