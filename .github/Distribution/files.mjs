// Independent, explicit distribution inputs. Never recurse through a host or its local SDKs.
const under = (dir, names) => names.map(name => dir + '/' + name)

export const distFiles = [
  'index.html', 'JobsIMHostChat.js', 'Logo.svg', 'Fonts/SourceSans3.ttf', 'Fonts/OFL.txt',
  'Licenses/Lucide.txt', 'Licenses/react-dom.txt', 'Licenses/react.txt', '资源出处.md',
  ...under('website', ['index.html', 'Globe.svg', 'Layers.svg', 'Stars.svg', 'architecture-flowcharts.json',
    'deployment-flowcharts.json', 'diagram-viewport.js', 'earth.js', 'mermaid.min.js', 'page-jump.css',
    'page-jump.js', 'space.css', 'style.css', 'translations.js', 'website.js',
    ...under('JobsIMKits', ['index.html', 'kit.svg', 'languages.js', 'postcard.svg', 'site.css', 'site.js']),
    ...under('JobsMobileDB', ['index.html', 'site.css', 'Results/latest.json', 'Dist/THREE-LICENSE.txt',
      'Dist/Example.cpp.txt', 'Dist/Support.hpp.txt', 'Dist/jmdb.h.txt', 'Dist/layers.js', 'Dist/main.js'])])
]
