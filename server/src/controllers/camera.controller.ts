import { Request, Response } from 'express';
import { ICameraService } from '../services/camera.service.js';

export class CameraController {
  constructor(private readonly cameraService: ICameraService) {}

  /** Returns the stored camera list; never calls the upstream portal. */
  public getCameras = async (_req: Request, res: Response): Promise<void> => {
    try {
      const cameras = await this.cameraService.getCameras();
      res.json({ success: true, data: cameras });
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Internal Server Error';
      res.status(500).json({ success: false, error: message });
    }
  };

  /** Refresh the DB from tuongtac.hue.gov.vn (weekly gate applies unless force=true). */
  public syncCameras = async (req: Request, res: Response): Promise<void> => {
    try {
      const force = req.query.force === 'true' || req.query.force === '1';
      const result = await this.cameraService.syncCameras(force);
      res.json({ success: !result.error, data: result });
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Internal Server Error';
      res.status(500).json({ success: false, error: message });
    }
  };
}
