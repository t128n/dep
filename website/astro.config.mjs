import starlight from '@astrojs/starlight'
import { defineConfig } from 'astro/config'
import linksValidator from 'starlight-links-validator'

export default defineConfig({
  site: process.env.SITE,
  base: process.env.BASE ?? '/',
  trailingSlash: 'always',
  integrations: [
    starlight({
      title: 'dep',
      description: 'dep keeps apps on a Windows server at their newest GitHub release.',
      favicon: '/favicon.svg',
      social: [{ icon: 'github', label: 'GitHub', href: 'https://github.com/t128n/dep' }],
      customCss: ['@fontsource-variable/sofia-sans', './src/styles/docs.css'],
      disable404Route: false,
      plugins: [linksValidator({ errorOnRelativeLinks: false })],
      sidebar: [
        { label: 'Start here', items: ['docs', 'docs/install', 'docs/first-app'] },
        {
          label: 'Releases',
          items: ['docs/guides/releases', 'docs/guides/failures', 'docs/guides/rollback'],
        },
        {
          label: 'Running apps',
          items: ['docs/guides/health', 'docs/guides/data', 'docs/guides/secrets', 'docs/guides/accounts', 'docs/guides/runtimes', 'docs/guides/proxy', 'docs/guides/remove'],
        },
        {
          label: 'Reference',
          items: ['docs/reference/commands', 'docs/reference/score', 'docs/reference/app-settings', 'docs/reference/server-settings', 'docs/reference/folders'],
        },
      ],
    }),
  ],
})
