import createMiddleware from 'next-intl/middleware';
export default createMiddleware({ locales: ['en', 'ml', 'ta'], defaultLocale: 'en', localePrefix: 'always' });
export const config = { matcher: ['/((?!api|_next|.*\\..*).*)'] };
