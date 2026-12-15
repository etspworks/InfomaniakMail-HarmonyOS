export class ScheduleRequest {
  /** ScheduleType: 'snooze' | 'scheduledDraft'. */
  type: string = 'snooze';
  initialDate: Date | undefined = undefined;
  isUpdating: boolean = false;
  onDate: (d: Date) => void = () => {
  };
  onDismiss: () => void = () => {
  };
}
