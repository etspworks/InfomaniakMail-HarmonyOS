import { vibrator } from '@kit.SensorServiceKit';

/** UIImpactFeedbackGenerator of iOS: a short touch vibration (intensity 0..100). */
export function impact(intensity: number = 60): void {
  try {
    vibrator.startVibration({ type: 'preset', effectId: 'haptic.clock.timer', count: 1, intensity: intensity },
      { id: 0, usage: 'touch' }).catch(() => {
      });
  } catch (e) {
  }
}
