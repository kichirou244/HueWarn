import dotenv from 'dotenv';

dotenv.config();

export interface AppConfig {
  port: number;
  sqlitePath: string;
  vwater: {
    baseUrl: string;
    orgUuid: string;
    username: string;
    password: string;
    targetStationIds: string[];
  };
  vrain: {
    baseUrl: string;
    cityId: number;
  };
  hydro: {
    baseUrl: string;
    token: string;
    serviceId: string;
    stations: Array<{
      loaicongtrinh: number;
      tencongtrinh: number;
      name: string;
      river: string;
    }>;
  };
  sso: {
    baseUrl: string;
    clientId: string;
    tokenPath: string;
  };
  tuongtac: {
    baseUrl: string;
    token: string;
    refreshToken: string;
    hinhthucId: number;
    perPage: number;
    syncIntervalDays: number;
  };
  auth: {
    apiKey: string;
    apiSecret: string;
    rateLimitMax: number;
    rateLimitWindowMs: number;
    blockedIps: string[];
  };
  thresholds: {
    warning: number;
    danger: number;
    critical: number;
    rapidIncrease: number;
    rainChange: number;
  };
  cronSchedule: string;
}

export const config: AppConfig = {
  port: parseInt(process.env.PORT || '4007', 10),
  sqlitePath: process.env.SQLITE_PATH || 'huewarn.sqlite',
  vwater: {
    baseUrl: process.env.VWATER_BASE_URL || 'https://hue.vfass.vn',
    orgUuid: process.env.VWATER_ORG_UUID || 'a2222302-d07a-4503-93da-e35685565be3',
    username: process.env.VWATER_USERNAME || 'thuathienhue',
    password: process.env.VWATER_PASSWORD || '123456',
    targetStationIds: ['841699255114', '841699255097'],
  },
  vrain: {
    baseUrl: process.env.VRAIN_BASE_URL || 'https://data.vrain.vn',
    cityId: 31,
  },
  hydro: {
    baseUrl: process.env.HYDRO_BASE_URL || 'https://sohoa.hue.gov.vn',
    token: process.env.HYDRO_TOKEN || '04898dfe-cf1b-43e8-9ead-3c6b9f4fc022',
    serviceId: process.env.HYDRO_SERVICE_ID || 'FBuJEaybjjCbAHM+znEEsA==',
    stations: [
      {
        loaicongtrinh: 1,
        tencongtrinh: 1,
        name: 'Thủy điện Hương Điền',
        river: 'Sông Bồ',
      },
      {
        loaicongtrinh: 1,
        tencongtrinh: 2,
        name: 'Thủy điện Bình Điền',
        river: 'Sông Hương',
      },
      {
        loaicongtrinh: 2,
        tencongtrinh: 3,
        name: 'Hồ Tả Trạch',
        river: 'Sông Hương',
      },
    ],
  },
  sso: {
    baseUrl: process.env.SSO_BASE_URL || 'https://sso.huecity.vn',
    clientId: process.env.SSO_CLIENT_ID || 'hues-app',
    tokenPath:
      process.env.SSO_TOKEN_PATH || '/auth/realms/hues/protocol/openid-connect/token',
  },
  tuongtac: {
    baseUrl: process.env.TUONGTAC_BASE_URL || 'https://tuongtac.hue.gov.vn',
    token: process.env.TUONGTAC_TOKEN || '',
    refreshToken: process.env.TUONGTAC_REFRESH_TOKEN || '',
    hinhthucId: parseInt(process.env.TUONGTAC_HINHTHUC_ID || '1', 10),
    perPage: parseInt(process.env.TUONGTAC_PER_PAGE || '100', 10),
    syncIntervalDays: parseFloat(process.env.TUONGTAC_SYNC_INTERVAL_DAYS || '7'),
  },
  auth: {
    apiKey: process.env.API_KEY || '',
    apiSecret: process.env.API_SECRET || '',
    rateLimitMax: parseInt(process.env.AUTH_RATE_LIMIT_MAX || '120', 10),
    rateLimitWindowMs: parseInt(process.env.AUTH_RATE_LIMIT_WINDOW_MS || '60000', 10),
    blockedIps: (process.env.AUTH_BLOCKED_IPS || '')
      .split(',')
      .map((ip) => ip.trim())
      .filter(Boolean),
  },
  thresholds: {
    warning: parseFloat(process.env.WATER_LEVEL_WARNING || '2.5'),
    danger: parseFloat(process.env.WATER_LEVEL_DANGER || '3.5'),
    critical: parseFloat(process.env.WATER_LEVEL_CRITICAL || '4.0'),
    rapidIncrease: parseFloat(process.env.RAPID_INCREASE_THRESHOLD || '0.5'),
    rainChange: 1.0,
  },
  cronSchedule: process.env.CRON_SCHEDULE || '*/10 * * * *',
};
