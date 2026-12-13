import runCheckTest from './RunCheck.test';
import diagnosticsTest from './Diagnostics.test';

export default function testsuite() {
  diagnosticsTest();
  runCheckTest();
}
