import { Res } from '../../common/Res';
import { TS } from '../../common/Styles';
import { Thread } from '../../api/Models';
import { ThreadView } from '../thread/ThreadView';
import { MoveView } from '../move/MoveView';
import { ComposeIntent, MoveRequest } from '../thread/ActionRunner';
import { ComposeView } from '../compose/ComposeView';
import { SelectComposeMailboxView } from '../compose/SelectComposeMailbox';
import { AttachmentPreview, PreviewRequest } from '../attachment/AttachmentPreview';
import { SettingsView } from '../settings/SettingsView';
import { SearchView } from '../search/SearchView';
import { HelpView } from '../menu/HelpView';
import { AIPropositionRequest, AIPropositionView } from '../ai/AIWriter';
import { EncryptionAdView, EncryptionPasswordView, EncryptionRequest } from '../encryption/Encryption';

/** Fallback for a route without its own page: shows its title. */
@ComponentV2
export struct FallbackPage {
  @Param title: string = '';

  build() {
    NavDestination() {
      Column() {
        Text(this.title)
          .attributeModifier(TS.body)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    }
    .title(this.title)
  }
}

@ComponentV2
export struct Routes {
  @Param name: string = '';
  @Param param: Object | null = null;

  composeIntent(): ComposeIntent {
    if (this.param instanceof ComposeIntent) {
      return this.param;
    }
    const c = new ComposeIntent();
    if (typeof this.param === 'string') {
      c.mode = 'mailto';
      c.url = this.param as string;
    }
    return c;
  }

  build() {
    if (this.name === 'thread') {
      ThreadView({ thread: this.param as Thread })
    } else if (this.name === 'compose') {
      ComposeView({ intent: this.composeIntent() })
    } else if (this.name === 'selectComposeMailbox') {
      SelectComposeMailboxView({ intent: this.composeIntent() })
    } else if (this.name === 'attachment') {
      AttachmentPreview({ request: this.param as PreviewRequest })
    } else if (this.name === 'settings') {
      SettingsView()
    } else if (this.name === 'search') {
      SearchView({ folderId: this.param as string })
    } else if (this.name === 'help') {
      HelpView()
    } else if (this.name === 'move') {
      MoveView({ request: this.param as MoveRequest })
    } else if (this.name === 'aiProposition') {
      AIPropositionView({ request: this.param as AIPropositionRequest })
    } else if (this.name === 'encryptionAd') {
      EncryptionAdView({ request: this.param as EncryptionRequest })
    } else if (this.name === 'encryptionPassword') {
      EncryptionPasswordView({ request: this.param as EncryptionRequest })
    } else {
      FallbackPage({ title: this.name })
    }
  }
}
