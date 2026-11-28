import express, { Express, Request } from 'express';
import cors from 'cors';
import { config } from './config/environment.js';
import { SqliteDatabase } from './database/sqlite.js';
import { VWaterClient } from './clients/vwater.client.js';
import { VRainClient } from './clients/vrain.client.js';
import { HydroClient } from './clients/hydro.client.js';
import { TuongTacClient } from './clients/tuongtac.client.js';
import { SsoClient } from './clients/sso.client.js';
import {
  SqliteAlertRepository,
  SqliteCameraRepository,
  SqliteDeviceTokenRepository,
  SqliteHistoricalRepository,
  SqliteStateCacheRepository,
} from './repositories/sqlite.repository.js';
import { WaterLevelService } from './services/water-level.service.js';
import { RainfallService } from './services/rainfall.service.js';
import { HydroElectricService } from './services/hydro-electric.service.js';
import { NotificationService } from './services/notification.service.js';
import { CameraService } from './services/camera.service.js';
import { CronService } from './services/cron.service.js';
import { WaterLevelController } from './controllers/water-level.controller.js';
import { RainfallController } from './controllers/rainfall.controller.js';
import { HydroElectricController } from './controllers/hydro-electric.controller.js';
import { DashboardController } from './controllers/dashboard.controller.js';
import { AlertController } from './controllers/alert.controller.js';
import { NotificationController } from './controllers/notification.controller.js';
import { CameraController } from './controllers/camera.controller.js';
import { createApiRouter } from './routes/api.routes.js';
import { createAuthMiddleware } from './middleware/auth.middleware.js';

export interface AppInstance {
  app: Express;
  cronService: CronService;
  sqliteDb: SqliteDatabase;
}

export function createApp(): AppInstance {
  const app = express();

  app.use(cors());
  // Behind nginx/Cloudrity: use X-Forwarded-For for rate limiting by real IP.
  app.set('trust proxy', 1);
  app.use(
    express.json({
      // Keep the exact bytes so the server can verify the client's body hash.
      verify: (req, _res, buf) => {
        (req as Request & { rawBody?: Buffer }).rawBody = Buffer.from(buf);
      },
    })
  );

  const sqliteDb = new SqliteDatabase(config.sqlitePath);
  const cacheRepository = new SqliteStateCacheRepository(sqliteDb);
  const alertRepository = new SqliteAlertRepository(sqliteDb);
  const deviceTokenRepository = new SqliteDeviceTokenRepository(sqliteDb);
  const historicalRepository = new SqliteHistoricalRepository(sqliteDb);
  const cameraRepository = new SqliteCameraRepository(sqliteDb);

  const vwaterClient = new VWaterClient(config);
  const vrainClient = new VRainClient(config);
  const hydroClient = new HydroClient(config);
  const tuongTacClient = new TuongTacClient(config);
  const ssoClient = new SsoClient(config);

  const waterLevelService = new WaterLevelService(
    vwaterClient,
    cacheRepository,
    historicalRepository,
    config
  );
  const rainfallService = new RainfallService(
    vrainClient,
    cacheRepository,
    historicalRepository,
    config
  );
  const hydroService = new HydroElectricService(
    hydroClient,
    cacheRepository,
    historicalRepository,
    config
  );
  const notificationService = new NotificationService(alertRepository, deviceTokenRepository);
  const cameraService = new CameraService(
    tuongTacClient,
    ssoClient,
    cameraRepository,
    cacheRepository,
    config
  );

  const cronService = new CronService(
    waterLevelService,
    rainfallService,
    hydroService,
    notificationService,
    cameraService,
    config
  );

  const waterLevelController = new WaterLevelController(waterLevelService);
  const rainfallController = new RainfallController(rainfallService);
  const hydroController = new HydroElectricController(hydroService);
  const dashboardController = new DashboardController(
    waterLevelService,
    rainfallService,
    hydroService,
    notificationService
  );
  const alertController = new AlertController(notificationService);
  const notificationController = new NotificationController(notificationService, cronService);
  const cameraController = new CameraController(cameraService);

  const apiRouter = createApiRouter(
    {
      waterLevelController,
      rainfallController,
      hydroController,
      dashboardController,
      alertController,
      notificationController,
      cameraController,
    },
    createAuthMiddleware(config, sqliteDb)
  );

  app.use('/api', apiRouter);

  app.get('/', (_req, res) => {
    res.json({ name: 'HueWarn API', status: 'ok', timestamp: new Date().toISOString() });
  });

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok', timestamp: new Date().toISOString() });
  });

  app.get('/api/health', (_req, res) => {
    res.json({ status: 'ok', timestamp: new Date().toISOString() });
  });

  return { app, cronService, sqliteDb };
}
