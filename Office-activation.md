# Office selects an unlicensed account after an update

An automatic Office update closed Excel and Outlook on a locked Windows computer. Both restarted within a minute. Excel reported an unlicensed product. Entering the licensed work email in Word silently selected an older account in another organization.

## What the evidence showed

The subscription was active in Microsoft 365. Local Office diagnostics found no license. Windows, Outlook and the Office identity registry still named the expected user. Those checks alone could not establish which account Office would select.

Older Microsoft sign-in records carried the same email across organizations. The older account listed it as a sign-in hint. One linked record showed the expected email alongside the older login. Both home accounts matched the address, but only the older one was associated with Office. The overlap predated the update by more than a year.

The updater recorded a locked computer, automatic shutdown of both applications, update completion and restart. This likely exposed the existing conflict. There was no direct evidence that the update revoked the license, changed the association or explicitly signed the user out. Unrelated directory errors also occurred before the update. Cloud sign-in history was unavailable under the subscription.

## Diagnosis and repair used on this computer

1. Check the subscription and desktop apps entitlement in the intended organization. Compare the directory and user IDs with local Office licensing diagnostics. Record the user displayed after sign-in. Protect open work before restarting apps.
2. Check Office update history and Windows sign-in events around the incident. Compare the current Office user with the subscription owner in File > Account. Try Switch account first when the correct account is available.
3. Inspect the home records in %LOCALAPPDATA%\Microsoft\OneAuth\accounts locally. Compare email, login_name, account_hints, realm and association_status. Linked records can carry historical addresses. Match the actual home user and organization independently. Never upload these files.
4. In this case the empty Word session was closed and the two home records were backed up privately. The repair changed only com.microsoft.Office inside association_status. The older identity went from associated to disassociated and the licensed identity went from disassociated to associated. This was a targeted local repair. Do not apply it blindly to other profiles. Preserve other app associations and linked records. For rollback, reverse only the changed fields after checking current values.
5. Reopen Word. Confirm the user and subscription owner agree. The existing Excel session still showed the old user even after obtaining the correct subscription. Select Switch account, choose the licensed user, then close and reopen Excel after protecting work. Restore the original workbooks without changing their security settings.

## Verification and prevention

Office diagnostics changed from no local license to Licensed and Provisioned. The diagnostic email was empty, so the user and directory identifiers were checked against the licensed account. Word showed the intended subscription. Both reopened Excel titles lost the unlicensed warning. Editing controls were enabled in the ordinary workbook and Protected View remained active on the other. Both local selections persisted after reopening.

The correction leaves the older account available to other apps. It does not erase historical hints or change either organization. Keep automatic updates enabled. If the problem returns, capture the displayed user, subscription owner, local license state and update timestamps before signing out. Check whether the older association returned. Investigate current directory aliases only if evidence points there. A later update cycle has not yet been tested.

Private account details, identifiers, backup locations and workbook names are intentionally excluded from this public guide.
