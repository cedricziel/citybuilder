/** The props for an `<img>` of `@2x` art: it shows at its point size and stays sharp. */
export const retina = (src: string) => ({ srcSet: `${src} 2x` });
