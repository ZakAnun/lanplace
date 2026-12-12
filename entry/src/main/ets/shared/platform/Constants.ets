export const PRIVACY_ACCEPTED_KEY: string = 'privacy_accepted_v4';
export const PREFS_NAME: string = 'bluescopes_prefs';
export const PRIVACY_POLICY_URL: string = 'https://zakanun.github.io/lanplace/legal/privacy-zh.html';
export const PRIVACY_POLICY_URL_EN: string = 'https://zakanun.github.io/lanplace/legal/privacy-en.html';

export function privacyPolicyUrlForLanguage(language: string | undefined): string {
  if (language === undefined) {
    return PRIVACY_POLICY_URL;
  }
  if (language.toLowerCase().indexOf('en') === 0) {
    return PRIVACY_POLICY_URL_EN;
  }
  return PRIVACY_POLICY_URL;
}
