<?php // Creates an API token for the test admin; Matomo needs one before it accepts visits with a date in the past.
define('PIWIK_DOCUMENT_ROOT','/var/www/html'); define('PIWIK_INCLUDE_PATH','/var/www/html'); define('PIWIK_USER_PATH','/var/www/html');
require_once PIWIK_INCLUDE_PATH.'/core/bootstrap.php';
if (!Piwik\Common::isPhpCliMode()) exit(1);
$e = new Piwik\Application\Environment('cli'); $e->init();
Piwik\Access::getInstance()->setSuperUserAccess(true); Piwik\Plugin\Manager::getInstance()->loadActivatedPlugins();
$m = new Piwik\Plugins\UsersManager\Model(); $t = $m->generateRandomTokenAuth();
$m->addTokenAuth('admin', $t, 'dataset', Piwik\Date::now()->getDatetime()); echo $t;
