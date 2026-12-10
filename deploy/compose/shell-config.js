// Runtime config for the compose stack; browser-facing URLs, so host ports.
window.__PLATE_CONFIG__ = {
  APP_TITLE: 'Plate Platform',
  APP_DESCRIPTION: 'Platform Engineering Solution',

  AUTH_ENABLED: false,

  INFRASTRUCTURE_API_URL: 'http://localhost:8081/api/v1',
  FLOWS_API_URL:          'http://localhost:8086/api/v1',
  ASSURE_API_URL:         'http://localhost:8085/api/v1',
  WORKLOADS_API_URL:      'http://localhost:8088/api/v1',
  AI_CHAT_API_URL:        'http://localhost:3010',
  COST_API_URL:           'http://localhost:8090',

  ENABLE_DARK_MODE: true,
  ENABLE_ANALYTICS: false,

  // MFEs are built with --base=/mfe/<name>/ and served by the same nginx as the shell.
  MFE_REMOTES: {
    originMfe:    { url: 'http://localhost:3000/mfe/origin/assets/remoteEntry.js',    required: true },
    workloadsMfe: { url: 'http://localhost:3000/mfe/workloads/assets/remoteEntry.js', required: true },
    assureMfe:    { url: 'http://localhost:3000/mfe/assure/assets/remoteEntry.js',    required: true },
    flowsMfe:     { url: 'http://localhost:3000/mfe/flows/assets/remoteEntry.js',     required: true },
    plateaiMfe:   { url: 'http://localhost:3000/mfe/plateai/assets/remoteEntry.js',   required: false },
  },

  FEATURE_ENDPOINTS: [
    'http://localhost:8081/api/v1',
    'http://localhost:8085/api/v1',
    'http://localhost:8086/api/v1',
    'http://localhost:8088/api/v1',
  ],
}
