import localUnitTest from './LocalUnit.test';
import permissionPurposeTest from './PermissionPurpose.test';
import privacyDialogLayoutTest from './PrivacyDialogLayout.test';

export default function testsuite() {
  localUnitTest();
  permissionPurposeTest();
  privacyDialogLayoutTest();
}
