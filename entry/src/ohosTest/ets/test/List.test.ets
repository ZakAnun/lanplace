import permissionPurposeTest from '../../../test/PermissionPurpose.test';
import privacyDialogLayoutTest from '../../../test/PrivacyDialogLayout.test';
import agcAuditFlowTest from './AgcAuditFlow.test';

export default function testsuite() {
  permissionPurposeTest();
  privacyDialogLayoutTest();
  agcAuditFlowTest();
}
