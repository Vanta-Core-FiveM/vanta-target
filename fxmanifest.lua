fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_experimental_fxv2_oal 'yes'
name 'vanta-target'
author 'Vanta Core'
description 'Look-and-interact targeting for Vanta Core, forked from qb-target. No PolyZone needed.'
version '1.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-target'

-- Lets resources that use exports['qb-target'] or depend on qb-target run with this one instead.
provide 'qb-target'

ui_page 'html/index.html'

client_scripts {
	'config.lua',
	'zones.lua',
	'client.lua',
	'registration.lua',
	'peds.lua',
}

files {
	'data/*.lua',
	'html/*.html',
	'html/*.css',
	'html/*.js'
}

dependency 'vanta-core'
